#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); trap 'rm -rf -- "$tmp"' EXIT
cp install/igirr.sh "$tmp/igirr.sh"
if bash "$tmp/igirr.sh" >/dev/null 2>&1; then exit 1; fi
mkdir -p "$tmp/igirr" "$tmp/.config/igirr"
printf 'saved\n' > "$tmp/.config/igirr/config"
printf '#!/bin/bash\nprintf "<%%s>\\n" "$@"\n' > "$tmp/igirr/igirr.sh"
[[ $(bash "$tmp/igirr.sh" 'hello world' 'second') == $'<hello world>\n<second>' ]]
[[ $(<"$tmp/.config/igirr/config") == saved ]]
echo 'PASS: launcher finds the payload and forwards arguments'
