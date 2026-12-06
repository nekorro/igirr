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
[[ $(progress_transfer_text 13107200 50331648 2202010) == '12.5 MiB / 48.0 MiB · 2.1 MiB/s' ]]
[[ $(progress_transfer_text 1024 - 0) == '1.0 KiB · 0 B/s' ]]
printf 'HTTP/1.1 302 Found\r\nContent-Length: 42\r\n\r\n' > "$state/headers"
if progress_response_size "$state/headers"; then exit 1; fi
printf 'HTTP/1.1 200 Connection established\r\n\r\nHTTP/2 200\r\ncOnTeNt-LeNgTh: 50331648\r\n\r\n' > "$state/headers"
[[ $(progress_response_size "$state/headers") == 50331648 ]]
printf 'HTTP/2 200\r\nTransfer-Encoding: chunked\r\nContent-Length: 42\r\n\r\n' > "$state/headers"
[[ $(progress_response_size "$state/headers") == - ]]
printf 'HTTP/2 200\r\nContent-Length: 8192\r\n\r\n' > "$state/headers"
printf '%2048s' '' > "$state/payload"
printf '50\tGame name\t%s\t%s\t-\n50\tChecking file\n' "$state/payload" "$state/headers" |
    progress_frames > "$state/frames"
grep -Fxq '2.0 KiB / 8.0 KiB · 0 B/s' "$state/frames"
[[ $(grep -c '/s$' "$state/frames") == 1 ]]
grep -Fq 'Checking file' "$state/frames"
[[ $(progress_millis '1796571287,125000') == 1796571287125 ]]
{
    printf '25\tGrowing file\t%s\t%s\t-\n' "$state/payload" "$state/headers"
    sleep 0.4
    printf '%4096s' '' >> "$state/payload"
    sleep 1.5
    printf '%8192s' '' > "$state/second"
    printf '50\tNext transfer\t%s\t%s\t-\n' "$state/second" "$state/headers"
} | progress_frames > "$state/live-frames"
grep -Eq '^6\.0 KiB / 8\.0 KiB · [1-9][0-9.]* (B|KiB)/s$' "$state/live-frames"
grep -Fxq '8.0 KiB / 8.0 KiB · 0 B/s' "$state/live-frames"
echo 'PASS: batch counts, catalog stages, transfer size and speed'
