#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
source ./igirr.sh
state=$(mktemp -d); session=$state; trap 'rm -rf -- "$state"' EXIT
[[ $(roms_folder "$state" NES /default) == /default ]]
save_roms_folder "$state" NES '/media/usb0/My ROMs/'
[[ $(roms_folder "$state" NES /default) == '/media/usb0/My ROMs' ]]
[[ $(roms_folder "$state" SNES /default) == /default ]]
if save_roms_folder "$state" NES relative; then exit 1; fi
ui() { return 1; }
if menu_roms_folder NES 'Nintendo' '/media/usb0/My ROMs'; then exit 1; fi
[[ $(roms_folder "$state" NES /default) == '/media/usb0/My ROMs' ]]
try_op() { [[ -f $session/cookies ]] || return 12; }
ui() { [[ $1 == --yesno ]]; }
menu_login() { : > "$session/cookies"; }
with_login_retry try_op
rc=0; with_login_retry bash -c 'exit 12' || rc=$?
[[ $rc == 12 ]]
[[ $(awk -F '\t' '$6=="console"{n++} END{print n+0}' data/systems.tsv) == 42 ]]
[[ $(awk -F '\t' '$6=="computer"{n++} END{print n+0}' data/systems.tsv) == 10 ]]
ui() { [[ $1 != --yesno ]] || return 1; }
catalog_refresh() { printf '%s\n' "$2" >> "$state/refreshed"; }
menu_refresh_catalogs NES SNES
[[ ! -e $state/refreshed ]]
ui() { return 0; }
catalog_refresh() { printf '%s\n' "$2" >> "$state/refreshed"; [[ $2 != NES ]]; }
menu_refresh_catalogs NES SNES
[[ $(<"$state/refreshed") == $'NES\nSNES' ]]
printf '0\n' > "$state/step"
ui() {
    local n; n=$(<"$state/step"); printf '%s\n' "$((n+1))" > "$state/step"
    case $n in
        0) [[ $* == *'--extra-label Target folder --help-button --help-label Refresh --help-tags --no-cancel --menu Consoles | Esc: back '* && $* == *'NES Nintendo Entertainment System SNES Super Nintendo'* && $* != *'Commodore 64'* ]] || return 99; printf SNES; return 3 ;;
        1) [[ $1 == --title && $2 == 'Super Nintendo' && $4 == 'Target folder (absolute path)' && ${!#} == /media/fat/games/SNES ]] || return 99; printf '/media/usb0/My SNES' ;;
        2) [[ $1 == --default-item && $2 == SNES ]] || return 99; printf 'HELP SNES'; return 2 ;;
        3) [[ $1 == --yesno && $2 == 'Refresh the catalog for Super Nintendo?' ]] || return 0; return 1 ;;
        *) return 1 ;;
    esac
}
menu_category console
[[ $(roms_folder "$state" SNES /default) == '/media/usb0/My SNES' ]]
[[ $(<"$state/step") == 5 && $(<"$state/refreshed") == $'NES\nSNES' ]]
echo 'PASS: folder settings, highlighted system, login retry and batch refresh'
