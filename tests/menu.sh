#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
source ./igirr.sh
state=$(mktemp -d); session=$state; trap 'rm -rf -- "$state"' EXIT
mkdir -p "$state/cache"
printf '%s\n' $'A [USA].zip\t-\t-' $'B [USA].zip\t-\t-' $'C Japan.zip\t-\t-' > "$state/cache/NES.tsv"
printf '<datafile><game name="A"><rom name="A [USA].nes"/></game></datafile>' > "$state/list.dat"
printf '0\n' > "$state/step"
ui() {
    local n; n=$(<"$state/step"); printf '%s\n' "$((n+1))" > "$state/step"
    case $n in
        0) [[ $* == *'--extra-label Search --help-button --help-label Select all --help-tags --help-status --cancel-label Filter '* ]] || return 99; return 3 ;;
        1) printf '%s\n' $'Different [USA].zip\t-\t-' > "$state/cache/new.tsv"; mv -f "$state/cache/new.tsv" "$state/cache/NES.tsv"; printf '[usa]' ;;
        2) [[ $* == *'Clear search'* && $* == *'B [USA]'* && $* != *'C Japan'* ]] || return 99; return 1 ;;
        3) : ;;
        4) [[ $* == *'--cancel-label Clear filter'* && $* != *'B [USA]'* ]] || return 99; printf 'HELP 0\n'; return 2 ;;
        5) [[ $* == *'--help-label Clear selection'* ]] || return 99; printf '0\n' ;;
        6) [[ $1 == --yesno && $* == *'1 selected'* ]] || return 99 ;;
        7|8) : ;;
        *) return 255 ;;
    esac
}
pick_dat() { printf '%s/list.dat\n' "$state"; }
download_row() { printf '%s\n' "$3" >> "$state/published"; }
mapfile() { printf '%s\n' "$*" >> "$state/reads"; builtin mapfile "$@"; }
menu_system NES
[[ $(<"$state/published") == $'A [USA].zip\t-\t-' ]]
[[ $(wc -l < "$state/reads") == 3 ]]
echo 'PASS: literal case-insensitive search intersects DAT and bulk selection'
