#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
source ./igirr.sh
state=$(mktemp -d); session=$state; trap 'rm -rf -- "$state"' EXIT
mkdir -p "$state/cache"
printf '%s\n' $'A [USA].zip\t-\t-' $'B [USA].zip\t-\t-' $'C Japan.zip\t-\t-' > "$state/cache/NES.tsv"
printf '<datafile><game name="B"><rom name="B [USA].nes"/></game></datafile>' > "$state/list.dat"
printf '0\n' > "$state/step"
ui() {
    local n; n=$(<"$state/step"); printf '%s\n' "$((n+1))" > "$state/step"
    case $n in
        0) [[ $* == *'--extra-label Search --help-button --help-label Select/Clear all '* && $* == *'--cancel-label Filter '* ]] || return 99; printf '0\n2\n'; return 3 ;;
        1) printf '%s\n' $'Different [USA].zip\t-\t-' > "$state/cache/new.tsv"; mv -f "$state/cache/new.tsv" "$state/cache/NES.tsv"; printf '[usa]' ;;
        2) [[ $* == *'Clear search'* && $* == *'--cancel-label Filter '* && $* == *'2 files | 2 selected'* && $* == *'B [USA]'* && $* != *'C Japan'* ]] || return 99; return 1 ;;
        3) [[ $* == *'Matches: 1 files'* ]] || return 99 ;;
        4) [[ $* == *'1 files | 2 selected'* && $* == *'--cancel-label Clear filter '* && $* == *'1 B [USA].zip off'* && $* != *'A [USA]'* ]] || return 99; printf '1\n' ;;
        5) [[ $1 == --yesno && $* == *'3 selected'* ]] || return 99 ;;
        6) [[ $1 == --msgbox && $* == *'Saved: 3'* ]] || return 99 ;;
        7) [[ $* == *'1 files | 3 selected'* ]] || return 99; printf 'HELP 1\n1\n'; return 2 ;;
        8) [[ $* == *'1 files | 0 selected'* ]] || return 99; printf 'HELP 1\n'; return 2 ;;
        9) [[ $* == *'--cancel-label Clear filter '* && $* == *'1 files | 1 selected'* && $* == *'1 B [USA].zip on'* ]] || return 99; return 1 ;;
        10) [[ $* == *'--cancel-label Filter '* && $* == *'2 files | 1 selected'* && $* == *'1 B [USA].zip on'* ]]  || return 99; printf '1\n'; return 3 ;;
        11) [[ $* == *'3 files | 1 selected'* && $* == *'1 B [USA].zip on'* && $* == *'2 C Japan.zip off'* ]] || return 99; printf 'HELP 2\n1\n2\n'; return 2 ;;
        12) [[ $* == *'3 files | 0 selected'* ]] || return 99; return 255 ;;
        *) return 255 ;;
    esac
}
pick_dat() { printf '%s/list.dat\n' "$state"; }
download_row() { printf '%s\n' "$3" >> "$state/published"; }
mapfile() { printf '%s\n' "$*" >> "$state/reads"; builtin mapfile "$@"; }
menu_system NES </dev/null
[[ $(<"$state/step") == 13 ]]
[[ $(<"$state/published") == $'A [USA].zip\t-\t-\nB [USA].zip\t-\t-\nC Japan.zip\t-\t-' ]]
[[ $(wc -l < "$state/reads") == 2 ]]
echo 'PASS: selections survive search and DAT changes, including hidden downloads and bulk clear'
