#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
[[ -f lib/dat.sh ]] || { echo 'FAIL: DAT filter unavailable'; exit 1; }
source lib/dat.sh
s=$(mktemp -d); trap 'rm -rf -- "$s"' EXIT
printf '%s\n' $'A & B.zip\t42\t-' $'Bingo.zip\t-\t-' $'Disc/Bingo.chd\t-\t-' $'Part 1.chd\t-\t-' $'Path/Exact.chd\t-\t-' > "$s/catalog"
tee "$s/filter.dat" >/dev/null <<'XML'
<datafile><header><name>Test</name></header>
<game name="A &amp; B"><rom name="A &amp; B.nes" /></game>
<game name="Bingo"><rom name="Bingo.nes" /></game>
<game name="Part"><rom name="Part 1.chd"/><rom name="Part 2.chd"/></game>
<game name="Repeated"><rom name="Part 1.chd"/><rom name="Part 1.bin"/></game>
<machine name="Exact"><rom name="Path/Exact.chd"/></machine>
</datafile>
XML
before=$(sha1sum "$s/catalog")
[[ $(dat_filter "$s/filter.dat" "$s/catalog" "$s/out") == 'Matched: 2; missing: 0; ambiguous: 1; incomplete: 2' ]]
[[ $(<"$s/out") == $'A & B.zip\t42\t-\nPath/Exact.chd\t-\t-' ]]
printf '<broken' > "$s/bad"
if dat_filter "$s/bad" "$s/catalog" "$s/out" >/dev/null 2>&1; then exit 1; fi
[[ $(<"$s/out") == $'A & B.zip\t42\t-\nPath/Exact.chd\t-\t-' ]]
[[ $(sha1sum "$s/catalog") == "$before" ]]
echo 'PASS: DAT matching, ambiguity, complete titles, and immutable input'
