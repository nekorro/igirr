#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
source ./igirr.sh
state=$(mktemp -d); trap 'rm -rf -- "$state"' EXIT
session=$state/one; mkdir "$session"
ui() { case $1 in --inputbox) printf 'user@example.test';; --insecure) [[ $2 == --passwordbox ]] || return 1; printf 'synthetic secret';; *) return 0;; esac; }
archive_login() {
    local pass; IFS= read -r pass; [[ $pass == 'synthetic secret' ]]
    printf '# Netscape HTTP Cookie File\n.archive.org\tTRUE\t/\tTRUE\t0\tlogged-in-user\tu\n.archive.org\tTRUE\t/\tTRUE\t0\tlogged-in-sig\ts\n' > "$1/cookies"
}
menu_login
expected=$(<"$session/cookies")
[[ -f $state/archive.cookies && $(<"$state/archive.cookies") == "$expected" ]]
! grep -R -Fq 'synthetic secret' "$state"
session=$state/two; mkdir "$session"; archive_session_load "$state/archive.cookies" "$session/cookies"
[[ $(<"$session/cookies") == "$expected" ]]
printf '%s\n# Unexpected session data\n' "$expected" > "$state/unexpected"
if archive_session_load "$state/unexpected" "$session/cookies"; then
    echo 'FAIL: unexpected lines accepted in a saved session' >&2
    exit 1
fi
[[ $(<"$session/cookies") == "$expected" ]]
archive_login() { return 10; }
if menu_login; then exit 1; fi
[[ $(<"$session/cookies") == "$expected" && $(<"$state/archive.cookies") == "$expected" ]]
archive_session_forget
[[ ! -e $state/archive.cookies && ! -e $session/cookies ]]
ln -s /dev/null "$state/archive.cookies"
if archive_session_load "$state/archive.cookies" "$session/cookies"; then exit 1; fi
echo 'PASS: masked input, session persistence, failed login, forget and invalid cookie handling'
