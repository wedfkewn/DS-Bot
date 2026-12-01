#!/bin/sh
set -eu
cd "$(git rev-parse --show-toplevel)"
status=0
printf '%s\n' 'DS-Bot upstream'
sh scripts/sync-fork-release.sh --check || status=1
printf '\n%s\n' 'Swarm upstream'
sh scripts/swarm-upstream.sh --check || status=1
exit "$status"
