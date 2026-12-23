#!/usr/bin/env bash
# Makes a copy of web/ that can be hosted apart from the game server.
# usage: bin/build-site.sh OUTPUT_DIRECTORY https://GAME_SERVER
set -o errexit
set -o nounset
set -o pipefail
IFS=$'\n\t'

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_ROOT
readonly SERVER_PATTERN='^https?://[a-z0-9.-]+(:[0-9]+)?$'
readonly EMPTY_SERVER='<meta name="game-server" content="">'
readonly CHARSET='<meta charset="utf-8">'

die() {
    printf 'build-site: %s\n' "$1" >&2
    exit 1
}

# Caddy sends this as a header. A static host cannot, so the page carries it.
content_policy() {
    local server="$1"
    printf '%s' "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; font-src 'self'; " \
        "connect-src ${server} ws${server#http}; base-uri 'none'; form-action 'none'"
}

fill_in() {
    local page="$1" server="$2" html
    html="$(<"${page}")"
    [[ "${html}" == *"${EMPTY_SERVER}"* && "${html}" == *"${CHARSET}"* ]] || die "index.html has changed; update this script"
    html="${html/"${EMPTY_SERVER}"/<meta name=\"game-server\" content=\"${server}\">}"
    html="${html/"${CHARSET}"/${CHARSET}
    <meta http-equiv=\"Content-Security-Policy\" content=\"$(content_policy "${server}")\">}"
    printf '%s\n' "${html}" >"${page}"
}

main() {
    (($# == 2)) || die "usage: bin/build-site.sh OUTPUT_DIRECTORY https://GAME_SERVER"
    local output="$1" server="$2"
    [[ "${server}" =~ ${SERVER_PATTERN} ]] || die "not a server address: ${server}"
    [[ ! -e "${output}" ]] || die "${output} already exists"
    mkdir -p "$(dirname "${output}")"
    cp -R "${PROJECT_ROOT}/web" "${output}"
    fill_in "${output}/index.html" "${server}"
}

main "$@"
