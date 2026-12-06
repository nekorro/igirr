# dialog gauge input: one percent and one single-line status per update.
progress_frames() {
    local packet percent=${1:-0} message=${2:-Starting…} rc tick=0
    message=${message//[[:cntrl:]]/ }
    local -a activity=('|' '/' '-' '\')
    while :; do
        printf 'XXX\n%s\n%s  %s\nXXX\n' "$percent" "${activity[tick]}" "$message" || return
        rc=0; IFS= read -r -t 1 packet || rc=$?
        if ((rc == 0)); then
            percent=${packet%%$'\t'*}
            message=${packet#*$'\t'}
        elif ((rc <= 128)); then
            break
        fi
        tick=$(((tick+1)%4))
    done
}

progress_open() {
    [[ -t 0 ]] || return 0
    exec {progress_fd}> >(progress_frames "${progress_percent:-0}" "${progress_item:-}" |
        ui --gauge "$progress_title" 8 74 "${progress_percent:-0}" >/dev/null)
    progress_pid=$!
}

progress_update() (
    [[ -n ${progress_fd:-} ]] || return 0
    trap '' PIPE
    local message=${2//[[:cntrl:]]/ }
    printf '%s\t%s\n' "$1" "$message" >&"$progress_fd" 2>/dev/null || :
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
