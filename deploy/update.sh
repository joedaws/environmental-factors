#!/usr/bin/env bash
# Installs the newest release of the game, if this machine does not have it yet.
# Runs on the server, from a timer. It needs no secrets: it only installs a
# build that GitHub signed for the release workflow of this repository, and goes
# back to the previous one if the new one does not come up.
set -o errexit
set -o nounset
set -o pipefail
IFS=$'\n\t'

readonly REPOSITORY="joedaws/environmental-factors"
readonly SIGNER="${REPOSITORY}/.github/workflows/release.yml"
readonly BUILD="environmental_factors.tar.gz"
readonly SIGNATURE="${BUILD}.sigstore.json"
readonly SERVICE="environmental-factors.service"
readonly ROOT="${EF_ROOT:-/opt/environmental_factors}"
readonly SOCKET="${EF_SOCKET:-/run/environmental-factors/http.sock}"
readonly HEALTH_ATTEMPTS="${EF_HEALTH_ATTEMPTS:-30}"
readonly RELEASES_KEPT=3
readonly HTTP_ERROR=22
work=""

log() { printf 'update: %s\n' "$1" >&2; }

die() {
    log "$1"
    exit 1
}

# shellcheck disable=SC2317  # called by the EXIT trap below
clean_up() { [[ -z "${work}" ]] || rm -rf -- "${work}"; }

# Prints nothing if the file is not there. Anything else that goes wrong, such
# as no network, fails.
download() {
    local url="$1" target="$2" status=0
    curl --fail --silent --show-error --location --proto '=https' --max-time 300 \
        --output "${target}" "${url}" || status=$?
    ((status == 0 || status == HTTP_ERROR)) || die "could not download ${url}"
    return "${status}"
}

newest_release() {
    download "https://api.github.com/repos/${REPOSITORY}/releases/latest" "${work}/latest.json" || return 0
    jq --raw-output '.tag_name' "${work}/latest.json"
}

installed_release() {
    [[ -L "${ROOT}/current" ]] || return 0
    basename "$(readlink "${ROOT}/current")"
}

fetch() {
    local tag="$1" file
    for file in "${BUILD}" "${SIGNATURE}"; do
        download "https://github.com/${REPOSITORY}/releases/download/${tag}/${file}" "${work}/${file}" || return 1
    done
}

is_genuine() {
    gh attestation verify "${work}/${BUILD}" --bundle "${work}/${SIGNATURE}" --repo "${REPOSITORY}" \
        --signer-workflow "${SIGNER}" --source-ref "refs/tags/$1" --deny-self-hosted-runners >&2
}

unpack() {
    local tag="$1"
    mkdir "${work}/release"
    tar --extract --gzip --file "${work}/${BUILD}" --directory "${work}/release" --no-same-owner --strip-components=1
    chmod -R u=rwX,go=rX "${work}/release"
    # A copy that is already there was not in use, or this would not be running.
    rm -rf -- "${ROOT}/releases/${tag:?}"
    mv "${work}/release" "${ROOT}/releases/${tag}"
}

# Renaming the link over the old one leaves no moment without a release.
switch_to() {
    ln -s "releases/$1" "${work}/current"
    mv --no-target-directory "${work}/current" "${ROOT}/current"
}

is_healthy() {
    local attempt
    sudo systemctl restart "${SERVICE}" || return 1
    for ((attempt = 0; attempt < HEALTH_ATTEMPTS; attempt++)); do
        sleep 1
        if curl --fail --silent --max-time 2 --unix-socket "${SOCKET}" --output /dev/null http://game/api/health; then
            return 0
        fi
    done
    return 1
}

roll_back() {
    local bad="$1" previous="$2"
    touch "${ROOT}/failed/${bad}"
    [[ -n "${previous}" ]] || die "${bad} does not start, and there is no earlier release to go back to"
    switch_to "${previous}"
    is_healthy || die "${bad} does not start, and neither does ${previous}"
    die "${bad} does not start; went back to ${previous}"
}

remove_old_releases() {
    local -a releases=()
    local index
    # Newest first by when they were installed.
    mapfile -t releases < <(find "${ROOT}/releases" -mindepth 1 -maxdepth 1 -type d -printf '%C@ %p\n' | sort -rn | cut -d' ' -f2-)
    for ((index = RELEASES_KEPT; index < ${#releases[@]}; index++)); do
        rm -rf -- "${releases[index]}"
    done
}

main() {
    local tag previous tool
    for tool in curl gh jq sudo tar; do
        command -v "${tool}" >/dev/null || die "${tool} is not installed"
    done
    mkdir -p "${ROOT}/releases" "${ROOT}/failed"
    trap clean_up EXIT
    work="$(mktemp -d "${ROOT}/.incoming.XXXXXX")"

    tag="$(newest_release)"
    previous="$(installed_release)"
    [[ -n "${tag}" && "${tag}" != "${previous}" ]] || return 0
    [[ "${tag}" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "not a version: ${tag}"
    [[ ! -e "${ROOT}/failed/${tag}" ]] || { log "skipping ${tag}, which did not start before"; return 0; }
    fetch "${tag}" || { log "${tag} has no build yet"; return 0; }
    is_genuine "${tag}" || die "${tag} is not signed by ${SIGNER}; not installing it"

    unpack "${tag}"
    switch_to "${tag}"
    is_healthy || roll_back "${tag}" "${previous}"
    remove_old_releases
    log "now running ${tag}"
}

main "$@"
