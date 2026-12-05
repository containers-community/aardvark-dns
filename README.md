[![CI](https://github.com/podman-container-tools-community/aardvark-dns/actions/workflows/ci.yaml/badge.svg)](https://github.com/podman-container-tools-community/aardvark-dns/actions/workflows/ci.yaml)
[![Release](https://github.com/podman-container-tools-community/aardvark-dns/actions/workflows/release.yaml/badge.svg)](https://github.com/podman-container-tools-community/aardvark-dns/actions/workflows/release.yaml)
[![GitHub license](https://img.shields.io/github/license/podman-container-tools-community/aardvark-dns)](https://github.com/podman-container-tools-community/aardvark-dns/blob/main/LICENSE)
[![Current Release](https://img.shields.io/github/release/podman-container-tools-community/aardvark-dns.svg?logo=github)](https://github.com/podman-container-tools-community/aardvark-dns/releases/latest)

# aardvark-dns (community build)

Community-maintained, static binaries and packages of
[aardvark-dns](https://github.com/containers/aardvark-dns), the DNS server that
[netavark](https://github.com/podman-container-tools-community/netavark) starts so containers on a
network find each other by name. **These are not official releases.** They are built from
upstream source and are not supported by the upstream maintainers.

## Why this exists

Podman 6 and Buildah 1.44 need netavark and aardvark-dns 2.0 or newer. Debian 12 and 13,
Ubuntu 24.04 and 26.04 and RHEL 9 ship 1.x, and upstream publishes only a dynamically
linked amd64 binary for a recent glibc. This project provides:

- a static `aardvark-dns` binary (musl) for `linux/amd64` and `linux/arm64`,
- `.deb` and `.rpm` packages that replace the distribution's `aardvark-dns` package,
- every upstream release from 2.0 on.

It needs netavark 2.0 or newer, which
[podman-container-tools-community/netavark](https://github.com/podman-container-tools-community/netavark)
provides the same way.

## Install

### Packages

The packages are published through the
[distribution](https://github.com/podman-container-tools-community/distribution) repository, next
to netavark. They use epoch 5, above every distribution's aardvark-dns (Fedora 2, RHEL 9
3, RHEL 10 4, Debian and Ubuntu none), so they replace it and later distribution updates
don't switch back.

### Binaries

`aardvark-dns-linux-<arch>` in each release is the bare binary; install it as
`/usr/libexec/podman/aardvark-dns`, where netavark starts it. The
`aardvark-dns_<version>_linux_<arch>.tar.gz` archive also contains `Cargo.lock`.

## Verify a binary

Download the binary (or archive, or package), `checksums.txt` and
`checksums.txt.sigstore.json` from the release. The examples use aardvark-dns `v2.1.0`.

1. **Signature of the checksums**, proving the file came from this repository's release
   workflow on `main`:

   ```sh
   cosign verify-blob \
     --certificate-identity https://github.com/podman-container-tools-community/aardvark-dns/.github/workflows/release.yaml@refs/heads/main \
     --certificate-oidc-issuer https://token.actions.githubusercontent.com \
     --bundle checksums.txt.sigstore.json \
     checksums.txt
   ```

2. **Checksum of the binary**:

   ```sh
   sha256sum --check --ignore-missing checksums.txt
   ```

3. **Build provenance** (optional, needs the GitHub CLI):

   ```sh
   gh attestation verify aardvark-dns-linux-amd64 --repo podman-container-tools-community/aardvark-dns
   ```

Releases up to v2.1.0 were built before this repository moved here from the
`containers-community` organization: verify those with `containers-community` in place of
`podman-container-tools-community` in the identity and in `--repo`. Their packages are
signed with the containers-community key (fingerprint
`B9D5 3525 D52C 03C8 56ED 38D3 54CB 7EDE 7DE7 72B1`), later ones with the key of the
[distribution](https://github.com/podman-container-tools-community/distribution)
repository.

`aardvark-dns version` shows the commit and the build target
(`x86_64-unknown-linux-musl` or `aarch64-unknown-linux-musl`). Every release has an SBOM
per archive (`<archive>.sbom.json`), listing the crates from `Cargo.lock`.

## Trust model

- The source is upstream's Git tag. This repository holds build configuration and, only
  where a release does not build for musl otherwise, backports of fixes that are already
  on upstream's main branch ([hack/patches](hack/patches/README.md)). For such a release,
  `aardvark-dns version` shows the commit with the backport, not upstream's.
- The crates are fetched from crates.io with `cargo --locked`: cargo builds exactly the
  versions in upstream's `Cargo.lock` and checks every download against its checksum
  there.
- The binaries are compiled in a job without secrets. The job that signs and publishes
  takes them from there and compiles nothing, so a crate's build script never runs
  next to the signing key.
- Builds are reproducible: the build time in the binary is the upstream commit's time,
  build paths are remapped and symbols stripped.
- Releases are built and signed only by `release.yaml` on `main`, keyless with cosign
  through GitHub OIDC, with a GitHub build provenance attestation for every file. The
  packages are also signed with the GPG key of the distribution repository.

## Which versions are released

Every upstream release from v2.0.0 on, within hours of its upstream release.

## Reproduce locally

You need [mise](https://mise.jdx.dev) (installs Rust, cargo-zigbuild, zig, goreleaser and
the other tools pinned in [`mise.toml`](mise.toml)):

```sh
git clone --branch v2.1.0 https://github.com/containers/aardvark-dns
cd aardvark-dns
git clone https://github.com/podman-container-tools-community/aardvark-dns .build
printf '/.build/\n/dist/\n/.zig-cache/\n/target/\n' >> .git/info/exclude
# Backports for this release, as .github/actions/setup applies them
for patch in .build/hack/patches/v2.1.0/*.patch; do git apply --index "$patch"; done
git commit -m "Backported upstream fixes for v2.1.0" && git tag -f v2.1.0
mise install -C .build
GITHUB_REPOSITORY=podman-container-tools-community/aardvark-dns GITHUB_REPOSITORY_OWNER=podman-container-tools-community \
  mise exec -C .build -- goreleaser release --config .build/.goreleaser.yaml --clean --skip=publish,sign
sha256sum dist/aardvark-dns_*-unknown-linux-musl/aardvark-dns
```

The binary is reproducible apart from the backport commit's hash, which `aardvark-dns
version` shows.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
