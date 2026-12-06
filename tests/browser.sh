#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
source lib/browser.sh
tmp=$(mktemp -d); trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/Z folder"; touch "$tmp/A.dat" "$tmp/Z folder/é game.dat" "$tmp/Z folder/.hidden.dat"
ui() {
    case $* in
        *"DAT/fixdat: $tmp/Z folder"*) [[ $* == *'0 ../ 1 .hidden.dat 2 é game.dat' ]] || return 1; printf '2\n' ;;
        *"DAT/fixdat: $tmp"*) [[ $* == *'0 ../ 1 Z folder/ 2 A.dat' ]] || return 1; printf '1\n' ;;
        *) return 1 ;;
    esac
}
[[ $(pick_dat "$tmp") == "$tmp/Z folder/é game.dat" ]]
ui() { return 1; }
result=$(pick_dat "$tmp" && exit 99) && exit 1
[[ -z $result ]]
echo 'PASS: directory-first DAT browser and exact path selection'
