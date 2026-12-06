# Bash library: Archive.org transport and short-lived session cookies.

archive_curl() {
    local -a ca=()
    local bundle=${IGIRR_CA_BUNDLE:-/media/fat/Scripts/.config/downloader/cacert.pem}
    [[ ! -s $bundle ]] || ca=(--cacert "$bundle")
    curl -q --silent --proto '=https' --connect-timeout 10 "${ca[@]}" "$@"
}

archive_encode() {
    local LC_ALL=C ch encoded i
    for ((i=0; i<${#1}; i++)); do
        ch=${1:i:1}
        case $ch in
            [a-zA-Z0-9._~-]) printf '%s' "$ch" ;;
            *) printf -v encoded '%%%02X' "'$ch"; printf '%s' "$encoded" ;;
        esac
    done
}

archive_login() (
    set +x
    set -o pipefail
    umask 077
    local session=$1 email=$2 password= response status body cookies rc=0
    rm -f -- "$session/cookies" || return 11
    IFS= read -r password || :
    [[ -n $email && -n $password ]] || return 10
    response=$(
        { printf 'email='; archive_encode "$email"; printf '&password='; archive_encode "$password"; } |
        archive_curl --max-time 25 --header 'Content-Type: application/x-www-form-urlencoded' \
            --data-binary @- --write-out $'\n%{http_code}' 'https://archive.org/services/xauthn/?op=login'
    ) || return 11
    unset password
    status=${response##*$'\n'}
    body=${response%$'\n'*}
    case $status in 200) ;; 400|401|403) return 10 ;; *) return 11 ;; esac
    printf '%s' "$body" | jq -e 'type == "object" and (.success == true or .success == false)' >/dev/null 2>&1 || return 11
    printf '%s' "$body" | jq -e '.success' >/dev/null 2>&1 || return 10
    cookies=$(printf '%s' "$body" | jq -er '
      .values.cookies | ["logged-in-user", "logged-in-sig"][] as $name
      | if (.[$name] | type) == "string" then (.[$name] | split(";")[0]) else error("missing cookie") end
      | if length > 0 and (explode | all(. >= 33 and . <= 126 and . != 44)) then
          [".archive.org", "TRUE", "/", "TRUE", "0", $name, .] | join("\t")
        else error("invalid cookie") end' 2>/dev/null) || return 11
    unset body response
    printf '# Netscape HTTP Cookie File\n%s\n' "$cookies" > "$session/cookies" || rc=11
    if ((rc)); then rm -f -- "$session/cookies"; fi
    return "$rc"
)

archive_get() (
    local session=$1 url=$2 output=$3 reply status next rc attempt headers
    local -a cookie=() transfer=()
    [[ ! -s $session/cookies ]] || cookie=(--cookie "$session/cookies")
    for ((attempt=0; attempt<6; attempt++)); do
        [[ $url =~ ^https://([a-zA-Z0-9-]+\.)*archive\.org/[^[:space:][:cntrl:]]*$ && $url != *\\* ]] || { rm -f -- "$output"; return 11; }
        if [[ -n ${4:-} && -n ${progress_fd:-} ]]; then
            headers=$output.headers.$attempt
            transfer=(--dump-header "$headers" --suppress-connect-headers)
            if ((attempt)); then rm -f -- "$output" || return 13; fi
            progress_update "$progress_percent" "$progress_item" "$output" "$headers" "$4"
        fi
        rc=0
        reply=$(archive_curl --max-time 0 --speed-limit 1 --speed-time 45 --globoff "${cookie[@]}" "${transfer[@]}" \
            --output "$output" --write-out $'%{http_code}\n%{redirect_url}' "$url") || rc=$?
        if ((${#transfer[@]})); then progress_update "$progress_percent" "$progress_item"; fi
        if ((rc)); then
            rm -f -- "$output"
            if ((rc == 23)); then return 13; fi
            return 11
        fi
        status=${reply%%$'\n'*}
        case $status in
            200) [[ -s $output ]] && return 0; break ;;
            401|403) rm -f -- "$output"; return 12 ;;
            301|302|303|307|308)
                next=${reply#*$'\n'}; [[ $next != "$reply" && -n $next ]] || break
                url=$next ;;
            *) break ;;
        esac
    done
    rm -f -- "$output"
    return 11
)
