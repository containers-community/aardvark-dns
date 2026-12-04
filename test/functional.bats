#!/usr/bin/env bats
# Name resolution with the built aardvark-dns: run as root and rootless by
# hack/functional-test.sh inside upstream's podman image. IMAGE is a small image with
# BusyBox (nc, nslookup).

load helpers

NETWORK=functional-test

setup_file() {
  podman pull -q "${IMAGE}" >/dev/null
  podman network rm -f "${NETWORK}" >/dev/null 2>&1 || true
}

teardown_file() {
  podman rm -f -t 0 server published >/dev/null 2>&1 || true
  podman network rm -f "${NETWORK}" >/dev/null 2>&1 || true
}

@test "our aardvark-dns is installed" {
  run /usr/libexec/podman/aardvark-dns version
  [ "${status}" -eq 0 ]
  [[ "${output}" == *'"target": "x86_64-unknown-linux-musl"'* ]]
}

@test "network create" {
  run podman network create --subnet 10.89.42.0/24 "${NETWORK}"
  [ "${status}" -eq 0 ]
  run podman network inspect --format '{{range .Subnets}}{{.Subnet}}{{end}}' "${NETWORK}"
  [ "${status}" -eq 0 ]
  expect_output 10.89.42.0/24
}

@test "container gets an address on the network" {
  run podman run --rm --network "${NETWORK}" "${IMAGE}" ip -4 -o addr show eth0
  [ "${status}" -eq 0 ]
  [[ "${output}" == *"inet 10.89.42."* ]]
}

@test "containers reach each other by name" {
  podman run -d --name server --network "${NETWORK}" "${IMAGE}" \
    sh -c 'while true; do echo hello | nc -l -p 8080; done'
  run podman run --rm --network "${NETWORK}" "${IMAGE}" nslookup server
  [ "${status}" -eq 0 ]
  [[ "${output}" == *"10.89.42."* ]]
  run podman run --rm --network "${NETWORK}" "${IMAGE}" sh -c 'nc -w 5 server 8080 </dev/null'
  [ "${status}" -eq 0 ]
  expect_output hello
}

@test "aardvark-dns runs for the network" {
  run pgrep -f aardvark-dns
  [ "${status}" -eq 0 ]
}

@test "names outside the network resolve through the host's resolver" {
  run podman run --rm --network "${NETWORK}" "${IMAGE}" nslookup quay.io
  [ "${status}" -eq 0 ]
  [[ "${output}" == *"Address"* ]]
}

# On a network of its own: removing the containers above can fail inside the test
# container (rootless netns teardown), which teardown_file ignores.
@test "network rm" {
  podman network create "${NETWORK}-rm" >/dev/null
  run podman network rm "${NETWORK}-rm"
  [ "${status}" -eq 0 ]
  run podman network exists "${NETWORK}-rm"
  [ "${status}" -eq 1 ]
}
