#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
[[ -f lib/download.sh ]] || { echo 'FAIL: downloader unavailable'; exit 1; }
source lib/archive.sh
source lib/progress.sh
source lib/catalog.sh
source lib/download.sh
s=$(mktemp -d); trap 'rm -rf -- "$s"' EXIT
export s
archive_get() {
    case $fixture in
        valid|race) payload=UEsDBBQAAAAAAAAAIQCrijcMDgAAAA4AAAAIAAAARGVtby5uZXNmYWtlIHJvbSBieXRlc1BLAQIUAxQAAAAAAAAAIQCrijcMDgAAAA4AAAAIAAAAAAAAAAAAAACkgQAAAABEZW1vLm5lc1BLBQYAAAAAAQABADYAAAA0AAAAAAA= ;;
        traversal) payload=UEsDBBQAAAAAAAAAIQCrijcMDgAAAA4AAAAOAAAALi4vb3V0c2lkZS5uZXNmYWtlIHJvbSBieXRlc1BLAQIUAxQAAAAAAAAAIQCrijcMDgAAAA4AAAAOAAAAAAAAAAAAAACkgQAAAAAuLi9vdXRzaWRlLm5lc1BLBQYAAAAAAQABADwAAAA6AAAAAAA= ;;
        symlink) payload=UEsDBBQAAAAAAAAAIQCrijcMDgAAAA4AAAALAAAAc3ltbGluay5uZXNmYWtlIHJvbSBieXRlc1BLAQIUAxQAAAAAAAAAIQCrijcMDgAAAA4AAAALAAAAAAAAAAAAAACkoQAAAABzeW1saW5rLm5lc1BLBQYAAAAAAQABADkAAAA3AAAAAAA= ;;
        seven) payload=N3q8ryccAATaN/d6CAAAAAAAAABaAAAAAAAAAKvmRRMBAAN0ZXN0AAEEBgABCQgABwsBAAEhIQEADAQACAoBDH5/2AAABQEZDAAAAAAAAAAAAAAAABETAEQAZQBtAG8ALgBuAGUAcwAAABkAFAoBAIBJu0i6hN0BFQYBACCAgIEAAA== ;;
        raw) printf 'NES\032synthetic' > "$3"; return ;;
        forbidden) return 12 ;;
        empty) : > "$3"; return ;;
        corrupt) printf garbage > "$3"; return ;;
    esac
    printf '%s' "$payload" | base64 -d > "$3"
    if [[ $fixture == race ]]; then printf winner > "$s/dest/Demo.nes"; fi
}
catalog_ni_url() { printf 'https://archive.org/example?archive=demo'; }
check() {
    local rc=0
    download_row "$s" NES "${2:-$'game.zip\t-\t-'}" "$s/dest" || rc=$?
    [[ $rc == "$1" ]] || { printf 'FAIL: %s gave %s expected %s\n' "$fixture" "$rc" "$1"; exit 1; }
}
fixture=forbidden; check 12
for fixture in empty corrupt traversal symlink; do check 21; done
[[ -z $(find "$s/dest" -type f) && ! -e $s/outside.nes ]]
fixture=valid; check 21 $'game.zip\t-\t1111111111111111111111111111111111111111'
check 0
[[ $(<"$s/dest/Demo.nes") == 'fake rom bytes' ]]
printf keep > "$s/dest/Demo.nes"
check 20
[[ $(<"$s/dest/Demo.nes") == keep ]]
rm "$s/dest/Demo.nes"; fixture=race; check 20
[[ $(<"$s/dest/Demo.nes") == winner ]]
[[ -z $(find "$s/dest" -name '.igirr.*' -print) ]]
if command -v 7zr >/dev/null; then
    rm "$s/dest/Demo.nes"
    fixture=seven; check 0 $'game.7z\t-\t-'
    [[ $(<"$s/dest/Demo.nes") == test ]]
fi
fixture=valid
rc=0
download_row "$s" AO486 $'game.zip\t-\t-' "$s/dos" || rc=$?
[[ $rc == 21 && ! -e $s/dos/Demo.nes ]]
for title in 'Title A' 'Title B'; do
    download_row "$s" PSXUS "$title.zip"$'\t-\t-' "$s/disc"
    [[ $(<"$s/disc/$title/Demo.nes") == 'fake rom bytes' ]]
done
fixture=raw
download_row "$s" NES $'Nested/Raw.nes\t-\t-' "$s/cart"
[[ -s $s/cart/Nested/Raw.nes ]]
if command -v 7zr >/dev/null; then
    mkdir -p "$s/input/Nested" "$s/staging"
    printf test > "$s/input/Nested/Demo.nes"
    (cd "$s/input"; 7zr a -t7z "$s/nested.7z" Nested >/dev/null)
    download_unpack "$s/nested.7z" "$s/staging" 7z
    [[ $(<"$s/staging/files/Nested/Demo.nes") == test ]]
fi
echo 'PASS: verified, traversal-safe, non-overwriting downloads'
