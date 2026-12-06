# dialog gauge input: batch percent, status, and optional current transfer.
progress_bytes() {
    local bytes=$1 unit=0 div=1
    local -a units=(B KiB MiB GiB TiB)
    while ((unit < 4 && bytes / div >= 1024)); do
        div=$((div*1024)); unit=$((unit+1))
    done
    if ((unit)); then
        printf '%d.%d %s' "$((bytes/div))" "$(((bytes%div)*10/div))" "${units[unit]}"
    else
        printf '%d B' "$bytes"
    fi
}

progress_transfer_text() {
    progress_bytes "$1"
    if [[ $2 =~ ^[1-9][0-9]{0,15}$ ]]; then
        printf ' / '; progress_bytes "$2"
    fi
    printf ' · '; progress_bytes "$3"; printf '/s'
}

# Only use a complete 200 response; redirect/error bodies are not game data.
progress_response_size() {
    LC_ALL=C awk '
        {sub(/\r$/, "")}
        /^HTTP\// {success=($2==200 && tolower($0) !~ /connection established/); done=0; size=""; no_length=0; next}
        /^$/ && success {done=1; next}
        success && !done {
            name=tolower($0); sub(/:.*/, "", name)
            if (name=="transfer-encoding") no_length=1
            if (name=="content-length") {
                v=$0; sub(/^[^:]*:[ \t]*/, "", v); sub(/[ \t]+$/, "", v)
                if (v !~ /^[1-9][0-9]*$/ || length(v)>16 || (size!="" && size!=v)) no_length=1
                size=v
            }
        }
        END {if (!success || !done) exit 1; print (size=="" || no_length ? "-" : size)}
    ' "$1"
}
# Bash can format EPOCHREALTIME with either decimal separator.
progress_millis() {
    local seconds=${1%%[.,]*} fractional=${1#*[.,]}
    if [[ -n ${2-} ]]; then
        printf -v "$2" '%s%s' "$seconds" "${fractional:0:3}"
    else
        printf '%s%s\n' "$seconds" "${fractional:0:3}"
    fi
}

progress_frames() {
    local packet percent=${1:-0} message=${2:-Starting…} rc tick=0
    local payload= headers= total= response= bytes old_bytes=0 now last=0 rate stats
    message=${message//[[:cntrl:]]/ }
    local -a activity=('|' '/' '-' '\')
    while :; do
        stats=
        if [[ -n $payload && -f $headers ]]; then
            if [[ -z $response ]]; then response=$(progress_response_size "$headers") || response=; fi
            if [[ -n $response && -f $payload ]]; then
                bytes=$(stat -c %s -- "$payload" 2>/dev/null) || bytes=
                if [[ $bytes =~ ^[0-9]{1,16}$ ]]; then
                    progress_millis "$EPOCHREALTIME" now; rate=0
                    if ((last && now > last && bytes >= old_bytes)); then
                        rate=$(((bytes-old_bytes)*1000/(now-last)))
                    fi
                    old_bytes=$bytes; last=$now
                    if [[ $total =~ ^[1-9][0-9]{0,15}$ ]]; then
                        stats=$(progress_transfer_text "$bytes" "$total" "$rate")
                    else
                        stats=$(progress_transfer_text "$bytes" "$response" "$rate")
                    fi
                fi
            fi
        fi
        printf 'XXX\n%s\n%s  %s\n' "$percent" "${activity[tick]}" "$message" || return
        if [[ -n $stats ]]; then printf '%s\n' "$stats" || return; fi
        printf 'XXX\n' || return
        rc=0; IFS= read -r -t 1 packet || rc=$?
        if ((rc == 0)); then
            IFS=$'\t' read -r percent message payload headers total <<< "$packet"
            response=; last=0; old_bytes=0
        elif ((rc <= 128)); then
            break
        fi
        tick=$(((tick+1)%4))
    done
}

progress_open() {
    [[ -t 0 ]] || return 0
    exec {progress_fd}> >(progress_frames "${progress_percent:-0}" "${progress_item:-}" |
        ui --gauge "$progress_title" 10 74 "${progress_percent:-0}" >/dev/null)
    progress_pid=$!
}

progress_update() (
    [[ -n ${progress_fd:-} ]] || return 0
    trap '' PIPE
    local message=${2//[[:cntrl:]]/ }
    if [[ -n ${3:-} && $3 != *[[:cntrl:]]* && ${4:-} != *[[:cntrl:]]* ]]; then
        printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$message" "$3" "$4" "${5:-}" >&"$progress_fd" 2>/dev/null || :
    else
        printf '%s\t%s\n' "$1" "$message" >&"$progress_fd" 2>/dev/null || :
    fi
)

progress_close() {
    [[ -n ${progress_fd:-} ]] || return 0
    exec {progress_fd}>&-
    progress_fd=
    wait "$progress_pid" 2>/dev/null || :
}

catalog_stage() {
    progress_update "${progress_percent:-0}" "${progress_item:+$progress_item — }$1"
}
