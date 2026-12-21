#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
#
# test-docker-image.bash - postDockerTests hook: check each built image
# serves the site the way a deploy will rely on.
#
# The image of the platform this machine runs natively is started, and asked
# over HTTP for:
#
#   - the page, at / and at a path that is no file, which is how a link to a
#     view inside the page arrives
#   - the script the page names, compressed and plain
#   - the three paths the pod's probes ask for
#   - the title's prefix, from a folder mounted where the pod's ConfigMap is
#     and laid out as one is, and what is answered where there is none
#
# and each answer's headers are checked: the page must be asked for again
# each time, a file named for its contents may be kept for good, and every
# answer carries the content security policy.
#
# The other platform's image is not started. Its files are checked instead,
# from a container that is made and never started.
#
# Inputs (environment variables):
#   DOCKER_IMAGE_FULL_URI - The image built, without its platform suffix
#   DOCKER_PLATFORM       - The platforms built, comma separated
#   IMAGE_BUILD_COMMAND   - podman or docker (default: docker)
#   OUTPUT_SUB_PATH       - Build output directory (default: kaptain-out)
#
# Required tools: curl.
#
set -euo pipefail

DOCKER_IMAGE_FULL_URI="${DOCKER_IMAGE_FULL_URI:?DOCKER_IMAGE_FULL_URI is required}"
DOCKER_PLATFORM="${DOCKER_PLATFORM:?DOCKER_PLATFORM is required}"
IMAGE_BUILD_COMMAND="${IMAGE_BUILD_COMMAND:-docker}"
OUTPUT_SUB_PATH="${OUTPUT_SUB_PATH:-kaptain-out}"

CONTAINER_NAME="dashboard-kaptain-ui-standalone-test-$$"
WANTED_USER="4242:4242"

case "$(uname -m)" in
  x86_64|amd64) native_platform="linux/amd64" ;;
  aarch64|arm64) native_platform="linux/arm64" ;;
  *) native_platform="" ;;
esac

work_dir="${OUTPUT_SUB_PATH}/test-docker-image"
mkdir -p "${work_dir}"

cleanup() {
  "${IMAGE_BUILD_COMMAND}" rm -f "${CONTAINER_NAME}" > /dev/null 2>&1 || true
}
trap cleanup EXIT

fail() {
  echo "FAILED: $1" >&2
  "${IMAGE_BUILD_COMMAND}" logs "${CONTAINER_NAME}" 2>&1 | tail -20 >&2 || true
  exit 1
}

check_user() {
  local image="$1"
  local user
  user=$("${IMAGE_BUILD_COMMAND}" image inspect --format '{{.Config.User}}' "${image}")
  [[ "${user}" == "${WANTED_USER}" ]] || fail "${image} runs as '${user}', and should run as ${WANTED_USER}"
}

# One request. Leaves the body in ${work_dir}/body and the headers, lower
# case, in ${work_dir}/headers, and prints the status.
fetch() {
  local url="$1"
  shift
  local status
  status=$(curl -sS -m 10 -o "${work_dir}/body" -D "${work_dir}/headers.raw" -w '%{http_code}' "$@" "${url}")
  tr '[:upper:]' '[:lower:]' < "${work_dir}/headers.raw" | tr -d '\r' > "${work_dir}/headers"
  echo "${status}"
}

header_has() {
  grep -q "^$1: .*$2" "${work_dir}/headers"
}

test_by_running() {
  local image="$1"
  local platform="$2"

  check_user "${image}"

  # A ConfigMap's folder exactly as the kubelet lays it out in a pod: the
  # file in a folder named for when it was written, ..data a link to that
  # folder, and each key a link into ..data.
  local config_dir="${work_dir}/config"
  local written="..2026_12_21_11_23_27.1234567890"
  rm -rf "${config_dir}"
  mkdir -p "${config_dir}/${written}"
  printf '%s' "Acme's" > "${config_dir}/${written}/title-prefix"
  ln -s "${written}" "${config_dir}/..data"
  ln -s ..data/title-prefix "${config_dir}/title-prefix"

  "${IMAGE_BUILD_COMMAND}" run -d --name "${CONTAINER_NAME}" --platform "${platform}" \
    --read-only -v "$(cd "${config_dir}" && pwd):/public/config:ro" -p 127.0.0.1::8080 "${image}" > /dev/null
  local address
  address=$("${IMAGE_BUILD_COMMAND}" port "${CONTAINER_NAME}" 8080/tcp | head -1)
  local base="http://${address}"

  local tries=0
  until curl -fsS -m 2 -o /dev/null "${base}/liveness" 2> /dev/null; do
    tries=$((tries + 1))
    [[ ${tries} -gt 40 ]] && fail "${image} did not start serving at ${base}"
    sleep 0.25
  done

  local status
  status=$(fetch "${base}/")
  [[ "${status}" == "200" ]] || fail "/ answered ${status}"
  grep -q '<div id="root">' "${work_dir}/body" || fail "/ did not answer with the page"
  header_has "cache-control" "no-cache" || fail "the page may be kept by a browser: it must be asked for again each time"
  header_has "content-security-policy" "default-src 'self'" || fail "the page carries no content security policy"
  header_has "x-content-type-options" "nosniff" || fail "the page does not forbid guessing content types"

  local script
  script=$(grep -o '/assets/site-[A-Za-z0-9]*\.js' "${work_dir}/body" | head -1)
  local styles
  styles=$(grep -o '/assets/site-[A-Za-z0-9]*\.css' "${work_dir}/body" | head -1)
  [[ -n "${script}" && -n "${styles}" ]] || fail "the page names no script or no stylesheet"

  status=$(fetch "${base}/pipelines/any-pipeline?at=2026-12-01T00:00:00Z")
  [[ "${status}" == "200" ]] || fail "a path inside the page answered ${status}"
  grep -q '<div id="root">' "${work_dir}/body" || fail "a path inside the page did not answer with the page"
  header_has "cache-control" "no-cache" || fail "the page at a path inside it may be kept by a browser"

  status=$(fetch "${base}${script}")
  [[ "${status}" == "200" ]] || fail "${script} answered ${status}"
  header_has "cache-control" "immutable" || fail "${script} is named for its contents and should be kept for good"
  header_has "content-type" "javascript" || fail "${script} is not served as a script"
  header_has "content-security-policy" "default-src 'self'" || fail "${script} carries no content security policy"

  status=$(fetch "${base}${script}" -H 'Accept-Encoding: br')
  [[ "${status}" == "200" ]] || fail "${script} compressed answered ${status}"
  header_has "content-encoding" "br" || fail "${script} was not served compressed to a client that asked"

  status=$(fetch "${base}${styles}")
  [[ "${status}" == "200" ]] || fail "${styles} answered ${status}"
  header_has "content-type" "text/css" || fail "${styles} is not served as a stylesheet"

  local probe
  for probe in liveness readiness startup; do
    status=$(fetch "${base}/${probe}")
    [[ "${status}" == "200" ]] || fail "/${probe} answered ${status}"
    grep -q '^ok$' "${work_dir}/body" || fail "/${probe} answered with something other than its own file"
  done

  # The title's prefix is the ConfigMap's file as it is, asked for again each
  # time so that a change to it is seen.
  status=$(fetch "${base}/config/title-prefix")
  [[ "${status}" == "200" ]] || fail "/config/title-prefix answered ${status}"
  [[ "$(cat "${work_dir}/body")" == "Acme's" ]] || fail "/config/title-prefix did not answer with the mounted file"
  header_has "cache-control" "no-cache" || fail "the title's prefix may be kept by a browser"
  header_has "content-type" "text/html" && fail "the title's prefix is served as a page"

  # Where the ConfigMap has no such file the page is answered, as for any
  # path that is no file. The page tells that apart by its type.
  status=$(fetch "${base}/config/no-such-file")
  [[ "${status}" == "200" ]] || fail "a file the ConfigMap does not have answered ${status}"
  header_has "content-type" "text/html" || fail "a file the ConfigMap does not have was not answered with the page"

  cleanup
  echo "  serves the page, its files, the probes and the title's prefix, with the headers wanted, as ${WANTED_USER}, read-only"
}

test_without_running() {
  local image="$1"
  local platform="$2"

  check_user "${image}"

  local container
  container=$("${IMAGE_BUILD_COMMAND}" create --platform "${platform}" "${image}")
  local wanted
  for wanted in /public/index.html /public/liveness /public/readiness /public/startup /sws.toml; do
    if ! "${IMAGE_BUILD_COMMAND}" cp "${container}:${wanted}" - > /dev/null 2>&1; then
      "${IMAGE_BUILD_COMMAND}" rm "${container}" > /dev/null
      fail "${wanted} is not in ${image}"
    fi
  done
  "${IMAGE_BUILD_COMMAND}" rm "${container}" > /dev/null
  echo "  holds the page, the probes' files and the server's config; not started on this machine"
}

IFS=',' read -r -a platforms <<< "${DOCKER_PLATFORM}"

for platform in "${platforms[@]}"; do
  suffix="${platform//\//-}"
  image="${DOCKER_IMAGE_FULL_URI}-${suffix}"
  echo "--- ${image}"
  if [[ "${platform}" == "${native_platform}" ]]; then
    test_by_running "${image}" "${platform}"
  else
    test_without_running "${image}" "${platform}"
  fi
done

echo "Image tests passed"
