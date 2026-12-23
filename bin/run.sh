#!/usr/bin/env bash
# Runs the game: the Erlang server, with Caddy in front of it.
# Stops both when either one exits, or on Ctrl-C.
set -o errexit
set -o nounset
set -o pipefail
IFS=$'\n\t'

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_ROOT
readonly RELEASE="${PROJECT_ROOT}/_build/default/rel/environmental_factors/bin/environmental_factors"

die() {
    printf 'run: %s\n' "$1" >&2
    exit 1
}

# shellcheck disable=SC2317  # called by the EXIT trap below
stop_children() {
    # INTENTIONAL: one of the two has usually exited already.
    kill "${server_pid}" "${caddy_pid}" 2>/dev/null || true
    wait || true
}

command -v caddy >/dev/null || die "caddy is not installed"
[[ -x "${RELEASE}" ]] || die "no release found; run 'make build' first"

export EF_PORT="${EF_PORT:-8081}"
export EF_SITE="${EF_SITE:-:8080}"
export EF_DATA_DIR="${EF_DATA_DIR:-${PROJECT_ROOT}/data}"
export EF_WEB_ROOT="${EF_WEB_ROOT:-${PROJECT_ROOT}/web}"

server_pid=""
caddy_pid=""
trap stop_children EXIT
trap 'exit 130' INT TERM

"${RELEASE}" foreground &
server_pid="$!"
caddy run --config "${PROJECT_ROOT}/Caddyfile" --adapter caddyfile &
caddy_pid="$!"

printf 'Environmental Factors is starting on %s\n' "${EF_SITE}" >&2
# "wait -n" needs bash 4.3, and macOS ships 3.2, so check on both instead.
while kill -0 "${server_pid}" 2>/dev/null && kill -0 "${caddy_pid}" 2>/dev/null; do
    sleep 1
done
die "the server or Caddy stopped"
