#!/usr/bin/env bash
# Copy this launcher to /media/fat/Scripts/igirr.sh.
dir=$(cd -- "$(dirname -- "$0")" && pwd -P) || exit 1
payload=$dir/igirr/igirr.sh
if [[ ! -r $payload ]]; then
    printf 'igirr: missing %s\nSee the installation instructions in the README.\n' "$payload" >&2
    exit 1
fi
exec bash "$payload" "$@"
