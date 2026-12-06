#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
source ./igirr.sh
state=$(mktemp -d); trap 'rm -rf -- "$state"' EXIT
session=$state/runtime; mkdir "$session"
ui() { if [[ $1 == --msgbox ]]; then printf '%s\n' "$2" >> "$state/messages"; fi; return 0; }
progress_open() { :; }
progress_close() { :; }
frames=$(printf '50\tSecond game\n' | progress_frames 0 'First game')
[[ $frames == *$'\n0\n|  First game\n'* && $frames == *$'\n50\n/  Second game\n'* ]]
progress_update() { printf '%s:%s\n' "$1" "$2" >> "$state/progress"; }
download_row() { case $3 in A*) return 0;; B*) return 20;; C*) return 12;; esac; }
rows=(A B C D); declare -A selected=([0]=1 [1]=1 [2]=1 [3]=1)
system=NES; dest=/tmp/test
menu_download_selected
[[ $(<"$state/progress") == $'0:Downloading 1/4: A\n25:Downloading 2/4: B\n50:Downloading 3/4: C\n75:Processed 3/4 games.' ]]
grep -q 'not processed: 1' "$state/messages"
: > "$state/progress"
catalog_refresh() { catalog_stage 'Fetching catalog'; catalog_stage 'Processing catalog'; catalog_stage 'Saving catalog'; [[ $2 != NES ]]; }
menu_refresh_catalogs NES SNES
grep -q '^0:.*1/2.*Fetching catalog' "$state/progress"
grep -q '^50:.*2/2.*Processing catalog' "$state/progress"
grep -q '^100:' "$state/progress"
echo 'PASS: batch counts, early stop and catalog stages'
