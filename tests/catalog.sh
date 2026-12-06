#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
[[ -f lib/catalog.sh ]] || { echo 'FAIL: catalog unavailable'; exit 1; }
source lib/archive.sh
source lib/progress.sh
source lib/catalog.sh
s=$(mktemp -d); trap 'rm -rf -- "$s"' EXIT
archive_get() {
    case $2 in
        */metadata/ni-roms) printf '%s' '{"server":"ia902803.us.archive.org","dir":"/17/items/ni-roms"}' > "$3" ;;
        */metadata/chd_psx) printf '%s' '{"files":[{"name":"Folder/A & B.chd","size":"42","sha1":"1111111111111111111111111111111111111111"},{"name":"../evil.chd"},{"name":"metadata.xml"}]}' > "$3" ;;
        */view_archive.php*) printf '%s' "$html" > "$3" ;;
        *) return 11 ;;
    esac
}
html='<a href="//archive.org/download/ni-roms/roms/outer.zip/A%20%26%20B%27s.zip">file</a><a href="//archive.org/download/ni-roms/roms/outer.zip/Nested/Demo.nes">file</a>'
expected=$'A & B\x27s.zip\t-\t-\nNested/Demo.nes\t-\t-'
catalog_refresh "$s" NES "$s"
[[ $(<"$s/NES.tsv") == "$expected" ]]
html='<html>unavailable</html>'
if catalog_refresh "$s" NES "$s"; then exit 1; fi
[[ $(<"$s/NES.tsv") == "$expected" ]]
catalog_refresh "$s" PSXUS "$s"
[[ $(<"$s/PSXUS.tsv") == $'Folder/A & B.chd\t42\t1111111111111111111111111111111111111111' ]]
[[ $(cut -f1 data/systems.tsv | sort -u | wc -l) == $(wc -l < data/systems.tsv) ]]
[[ $(wc -l < data/systems.tsv) == 52 ]]
# A real NES catalog has roughly this many entries. Bound parsing time on ARM.
awk 'BEGIN {for (i=1;i<=6500;i++) printf "<a href=\"//archive.org/download/ni-roms/roms/outer.zip/Nested/Demo%%20%d%%20%%28USA%%29.zip\">ROM</a>\n",i}' > "$s/large.html"
if ! timeout 15 bash -c 'source lib/catalog.sh; catalog_parse_ni "$1"' -- "$s/large.html" > "$s/parsed"; then
    echo 'FAIL: parsing the NES-sized catalog exceeded 15 seconds' >&2; exit 1
fi
[[ $(wc -l < "$s/parsed") == 6500 ]]
grep -Fxq $'Nested/Demo 6500 (USA).zip\t-\t-' "$s/parsed"
echo 'PASS: system coverage, Archive metadata, and atomic cache refresh'
