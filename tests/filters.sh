#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
source lib/dat.sh
cmp <(cut -f1 data/systems.tsv | sort) <(tail -n +2 filters/coverage.tsv | cut -f1 | sort)
tmp=$(mktemp -d); trap 'rm -rf -- "$tmp"' EXIT
while IFS=$'\t' read -r id status source count reason; do
    [[ $id != ID ]] || continue
    if [[ $status == verified ]]; then
        [[ $count =~ ^[1-9][0-9]*$ ]]
        [[ $(xmllint --nonet --xpath 'count(/datafile/game)' "filters/$id.dat") == "$count" ]]
    else
        [[ $status == omitted && $count == 0 && -n $reason && ! -e filters/$id.dat ]]
    fi
done < filters/coverage.tsv
printf '%s\t-\t-\n' 'Mega Man 2 (USA).zip' 'Super Mario Bros. (World).zip' > "$tmp/expected"
cp "$tmp/expected" "$tmp/catalog"
printf '%s\t-\t-\n' 'Super Mario Bros. (Europe).zip' >> "$tmp/catalog"
dat_filter filters/NES.dat "$tmp/catalog" "$tmp/result" >/dev/null
cmp "$tmp/expected" "$tmp/result"
echo 'PASS: filter coverage and representative runtime match'
