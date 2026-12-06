#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
if [[ ! -r lib/archive.sh ]]; then echo 'FAIL: Archive.org client missing'; exit 1; fi
source lib/archive.sh
session=$(mktemp -d)
trap 'rm -rf -- "$session"' EXIT
curl() {
    local arg data= output= status=200
    for arg; do
        [[ $arg != *'s& +%?'* ]] || return 1
    done
    while (($#)); do
        case $1 in
            --data-binary) shift; [[ $1 == @- ]]; IFS= read -r data || : ;;
            --output) shift; output=$1 ;;
        esac
        shift
    done
    case $fixture in
        success|challenge|malformed|reject)
            [[ $data == 'email=reader%2Btest%40example.org&password=s%26%20%2B%25%3F' ]] || return 1
            case $fixture in
                success) printf '%s' '{"success":true,"values":{"cookies":{"logged-in-user":"name%40example.org; path=/","logged-in-sig":"synthetic-signature"}}}' ;;
                malformed) printf '<html>' ;;
                challenge) printf '<html>'; status=403 ;;
                reject) printf '%s' '{"success":false}' ;;
            esac
            ;;
        tls) return 60 ;;
        forbidden) printf 'Forbidden' > "$output"; printf '403\n'; return ;;
        empty) : > "$output"; printf '200\n'; return ;;
        redirect) printf '302\nhttps://archive.org.attacker.invalid/a'; : > "$output"; return ;;
        localfail) return 23 ;;
    esac
    printf '\n%s' "$status"
}
check_login() {
    local expected=$1 result rc=0
    result=$(builtin printf '%s' 's& +%?' | archive_login "$session" 'reader+test@example.org' 2>&1) || rc=$?
    [[ $result == '' && $rc == "$expected" ]] || { printf 'FAIL: %s login gave rc=%s (expected %s)\n' "$fixture" "$rc" "$expected"; exit 1; }
    if [[ $rc != 0 ]]; then [[ ! -e $session/cookies ]]; fi
}
fixture=success; check_login 0
[[ -s $session/cookies ]]
grep -q $'\tlogged-in-sig\tsynthetic-signature$' "$session/cookies"
for fixture in forbidden empty redirect localfail; do
    rc=0
    archive_get "$session" https://archive.org/download/example "$session/file" || rc=$?
    case $fixture in forbidden) [[ $rc == 12 ]];; localfail) [[ $rc == 13 ]];; *) [[ $rc == 11 ]];; esac
    [[ ! -e $session/file ]]
done
fixture=challenge; check_login 10
fixture=reject; check_login 10
fixture=tls; check_login 11
fixture=malformed; check_login 11
printf 'PASS: authentication form, private session, and failure handling\n'
