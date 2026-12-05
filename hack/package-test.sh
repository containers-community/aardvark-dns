#!/usr/bin/env bash
# Installs the built amd64 deb and rpm packages on the distributions they are for:
#   hack/package-test.sh <dist dir>
# aardvark-dns needs netavark 2, which the distributions here do not all ship: the newest
# netavark package from the podman-container-tools-community/netavark releases is installed with it
# (GH_TOKEN for the download). Without such a release the test is skipped.
# Each distribution runs in a docker container (needs network access to its mirrors),
# installs the distribution's aardvark-dns first, then ours over it, and checks that
# /usr/libexec/podman/aardvark-dns is ours and runs. DOCKER_ARGS adds arguments to docker
# run (e.g. proxy settings); APT_ARGS adds options to apt-get.
set -euo pipefail

DEB_IMAGES=(docker.io/library/debian:12 docker.io/library/debian:13 docker.io/library/ubuntu:24.04 docker.io/library/ubuntu:26.04)
RPM_IMAGES=(quay.io/almalinuxorg/almalinux:9 quay.io/almalinuxorg/almalinux:10 quay.io/fedora/fedora:43)
NETAVARK_REPO=podman-container-tools-community/netavark

dist="$(realpath "$1")"
version="$(jq -r .version "${dist}/metadata.json")"
netavark="$(mktemp -d)"
trap 'rm -rf "${netavark}"' EXIT
if ! gh release download --repo "${NETAVARK_REPO}" --dir "${netavark}" \
  --pattern 'netavark_*_amd64.deb' --pattern 'netavark-*.x86_64.rpm'; then
  echo "::warning::no netavark release in ${NETAVARK_REPO} to install with, skipping the package tests"
  exit 0
fi
deb="$(basename "${netavark}"/netavark_*_amd64.deb)"
rpm="$(basename "${netavark}"/netavark-*.x86_64.rpm)"
status=0

# Runs in each container, after the install; VERSION comes from docker run -e.
# shellcheck disable=SC2016 # expanded in the container
check='out="$(/usr/libexec/podman/aardvark-dns version)"
echo "${out}"
grep -q "\"version\": \"${VERSION}\"" <<<"${out}"
grep -q "\"target\": \"x86_64-unknown-linux-musl\"" <<<"${out}"'

for image in "${DEB_IMAGES[@]}"; do
  echo "=== ${image}" >&2
  # shellcheck disable=SC2086 # DOCKER_ARGS and APT_ARGS are split on purpose
  docker run --rm ${DOCKER_ARGS:-} -e VERSION="${version}" -v "${dist}:/dist:ro" -v "${netavark}:/netavark:ro" "${image}" bash -c "set -e
    export DEBIAN_FRONTEND=noninteractive
    apt-get ${APT_ARGS:-} update -qq
    apt-get ${APT_ARGS:-} install -y -qq aardvark-dns >/dev/null
    apt-get ${APT_ARGS:-} install -y -qq /dist/aardvark-dns_${version}_amd64.deb /netavark/${deb} >/dev/null
    dpkg-query -W -f '\${Version}\n' aardvark-dns netavark
    ${check}" || status=1
done

for image in "${RPM_IMAGES[@]}"; do
  echo "=== ${image}" >&2
  # shellcheck disable=SC2086 # DOCKER_ARGS is split on purpose
  docker run --rm ${DOCKER_ARGS:-} -e VERSION="${version}" -v "${dist}:/dist:ro" -v "${netavark}:/netavark:ro" "${image}" bash -c "set -e
    dnf install -y -q aardvark-dns >/dev/null
    dnf install -y -q /dist/aardvark-dns-${version}-1.x86_64.rpm /netavark/${rpm} >/dev/null
    rpm -q aardvark-dns netavark
    ${check}" || status=1
done

exit "${status}"
