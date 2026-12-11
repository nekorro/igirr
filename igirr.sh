#!/usr/bin/env bash
# igirr — Archive.org client for MiSTer FPGA.
set +x
app_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P) || exit 1
source "$app_dir/lib/archive.sh"
source "$app_dir/lib/progress.sh"
source "$app_dir/lib/catalog.sh"
source "$app_dir/lib/dat.sh"
source "$app_dir/lib/download.sh"
source "$app_dir/lib/settings.sh"
source "$app_dir/lib/browser.sh"

ui() { dialog --stdout --clear --backtitle igirr "$@"; }

menu_login() {
    local email pass rc=0 pending
    email=$(ui --inputbox 'Archive.org email' 8 62) || return 1
    pass=$(ui --insecure --passwordbox 'Archive.org password' 8 62) || return 1
    pending=$(mktemp -d "$session/login.XXXXXX") || return 1
    builtin printf '%s\n' "$pass" | archive_login "$pending" "$email" || rc=$?
    unset pass email
    if ((rc == 0)); then
        mv -fT -- "$pending/cookies" "$session/cookies" || rc=11
    fi
    rm -rf -- "$pending"
    case $rc in
        0)
            if ! archive_session_load "$session/cookies" "$state/archive.cookies"; then
                ui --msgbox 'Signed in, but this session could not be saved.' 8 64 || :
            fi
            return 0 ;;
        10) ui --msgbox 'Sign-in denied or an interactive challenge is required.' 8 60 ;;
        *) ui --msgbox 'Archive.org sign-in could not be completed (network, TLS, or unexpected response).' 8 62 ;;
    esac
    return 1
}

menu_global_settings() {
    local action
    local -a systems=()
    while action=$(ui --menu 'Settings' 13 68 5 credentials 'Archive.org credentials' forget 'Forget Archive.org session' refresh 'Refresh all catalogs'); do
        case $action in
            credentials) menu_login || : ;;
            forget)
                if ui --yesno 'Forget the saved Archive.org session?' 8 68 && ! archive_session_forget; then
                    ui --msgbox 'Could not remove the saved session.' 8 68 || :
                fi ;;
            refresh)
                local ids
                if ids=$(cut -f1 "${IGIRR_SYSTEMS:-$app_dir/data/systems.tsv}") && [[ -n $ids ]]; then
                    mapfile -t systems <<< "$ids"
                    menu_refresh_catalogs "${systems[@]}"
                else
                    ui --msgbox 'Could not read the system registry.' 8 64 || :
                fi ;;
        esac
    done
}

menu_roms_folder() {
    local path
    path=$(ui --title "$2" --inputbox 'Target folder (absolute path)' 8 72 "$3") || return 1
    if ! save_roms_folder "$state" "$1" "$path"; then
        ui --msgbox 'Could not save this folder. Enter an absolute directory path.' 8 67 || :
        return 1
    fi
}

menu_refresh_catalogs() {
    local id record label question done_count=0 success=0 failed=0 total=$# login_prompted=0
    local progress_fd= progress_pid= progress_title='Refreshing catalogs' progress_percent=0 progress_item=
    ((total)) || return 0
    if ((total == 1)); then
        record=$(catalog_system "$1") || return 0
        IFS=$'\t' read -r _ label _ <<< "$record"
        question="Refresh the catalog for $label?"
    else
        question="Refresh all $total catalogs?"
    fi
    ui --yesno "$question" 8 72 || return 0
    progress_open
    for id; do
        if ! record=$(catalog_system "$id"); then
            failed=$((failed+1)); done_count=$((done_count+1)); continue
        fi
        IFS=$'\t' read -r _ label _ <<< "$record"
        progress_percent=$((100*done_count/total))
        done_count=$((done_count+1))
        progress_item="$done_count/$total: $label"
        catalog_stage 'Starting refresh'
        if with_login_retry catalog_refresh "$session" "$id" "$state/cache"; then
            success=$((success+1))
        else
            failed=$((failed+1))
        fi
    done
    progress_update 100 "Processed $done_count/$total catalogs."
    progress_close
    ui --msgbox "Catalogs refreshed: $success; failed: $failed." 8 64 || :
}

menu_category() {
    local category=$1 id label dest group picked rc focus= record
    local -a entries=() default=()
    while IFS=$'\t' read -r id label _ _ dest group; do
        if [[ $group == "$category" ]]; then entries+=("$id" "$label"); fi
    done < "${IGIRR_SYSTEMS:-$app_dir/data/systems.tsv}"
    ((${#entries[@]})) || return 0
    while :; do
        rc=0; default=(); [[ -z $focus ]] || default=(--default-item "$focus")
        picked=$(ui "${default[@]}" --ok-label Select --extra-button --extra-label 'Target folder' \
            --help-button --help-label Refresh --help-tags --no-cancel \
            --menu "${category^}s | Esc: back" 0 0 0 "${entries[@]}") || rc=$?
        case $rc in 0|3) ;; 2) picked=${picked#HELP } ;; *) break ;; esac
        record=$(catalog_system "$picked") || continue
        IFS=$'\t' read -r id label _ _ dest group <<< "$record"
        [[ $group == "$category" ]] || continue
        focus=$id
        case $rc in
            0) menu_system "$id" ;;
            2) menu_refresh_catalogs "$id" ;;
            3) menu_roms_folder "$id" "$label" "$(roms_folder "$state" "$id" "$dest")" || : ;;
        esac
    done
}

menu_main() {
    local action rc focus=console
    while :; do
        rc=0
        action=$(ui --default-item "$focus" --ok-label Select --extra-button --extra-label Settings \
            --cancel-label Quit --menu 'Choose a category' 12 60 4 console Consoles computer Computers) || rc=$?
        if [[ $action == console || $action == computer ]]; then focus=$action; fi
        case $rc in
            0) menu_category "$focus" ;;
            3) menu_global_settings ;;
            *) break ;;
        esac
    done
}

with_login_retry() {
    local rc=0 reopen=0
    "$@" || rc=$?
    if [[ $rc != 12 || ${login_prompted:-0} == 1 ]]; then return "$rc"; fi
    login_prompted=1
    if [[ -n ${progress_fd:-} ]]; then progress_close; reopen=1; fi
    if ui --yesno 'Archive.org denied access. Sign in and try once more?' 8 68 && menu_login; then
        if ((reopen)); then
            progress_open
            progress_update "$progress_percent" "$progress_item"
        fi
        "$@"
    else
        if ((reopen)); then progress_open; fi
        return "$rc"
    fi
}

download_status() {
    case $1 in
        0) printf 'saved' ;;
        12) printf 'Archive.org denied access to the file (HTTP 401/403)' ;;
        13) printf 'local write failed' ;;
        20) printf 'already present' ;;
        21) printf 'invalid file, path, archive, or checksum' ;;
        *) printf 'network or Archive.org download failure' ;;
    esac
}

menu_download_selected() {
    if ((${#selected[@]} == 0)); then
        ui --msgbox 'No games selected.' 7 55 || :
        return 0
    fi
    ui --yesno "${#selected[@]} selected. Download to $dest?" 8 72 || return 0
    local done_count=0 skip_count=0 failed=0 processed=0 rc row i login_prompted=0
    local total=${#selected[@]} last_error=
    local progress_fd= progress_pid= progress_title='Downloading games' progress_percent=0 progress_item=
    progress_open
    for i in "${!rows[@]}"; do
        [[ ${selected[$i]+set} ]] || continue
        row=${rows[i]}
        progress_percent=$((100*processed/total))
        progress_item="Downloading $((processed+1))/$total: ${row%%$'\t'*}"
        progress_update "$progress_percent" "$progress_item"
        rc=0; with_login_retry download_row "$session" "$system" "$row" "$dest" || rc=$?
        processed=$((processed+1))
        case $rc in
            0) done_count=$((done_count+1)) ;;
            20) skip_count=$((skip_count+1)) ;;
            *) failed=$((failed+1)); last_error="${row%%$'\t'*}: $(download_status "$rc")"
               [[ $rc != 12 ]] || break ;;
        esac
    done
    progress_update "$((100*processed/total))" "Processed $processed/$total games."
    progress_close
    ui --msgbox "Saved: $done_count; already present: $skip_count; failed: $failed; not processed: $((total-processed)).${last_error:+\nLast error: $last_error}" 10 72 || :
}

menu_system() (
    local system=$1 record label dest catalog filtered stats rc picks active_dat= query= needle=
    local i id filter_label search_label name mark offset=0 end count navigation view catalog_snapshot view_dirty=1
    local -a rows candidates visible args
    local -A selected=()
    record=$(catalog_system "$system") || return 1
    IFS=$'\t' read -r _ label _ _ dest _ <<< "$record"
    dest=$(roms_folder "$state" "$system" "$dest")
    catalog=$state/cache/$system.tsv
    if [[ ! -s $catalog ]]; then
        local progress_fd= progress_pid= progress_title="Loading the $label catalog" progress_percent=0 progress_item="$label" login_prompted=0
        progress_open
        catalog_stage 'Starting refresh'
        rc=0; with_login_retry catalog_refresh "$session" "$system" "$state/cache" || rc=$?
        if ((rc == 0)); then progress_update 100 'Catalog ready'; fi
        progress_close
        if ((rc)); then ui --msgbox "Catalog: $(download_status "$rc")" 8 68 || :; return 0; fi
    fi
    view=$(mktemp -d "$session/view.XXXXXX") || return 1
    trap 'rm -rf -- "$view"' EXIT
    catalog_snapshot=$view/catalog.tsv
    if ! cp -- "$catalog" "$catalog_snapshot"; then
        ui --msgbox 'Could not open the catalog.' 8 60 || :
        return 0
    fi
    catalog=$catalog_snapshot; filtered=$view/filtered.ids
    mapfile -t rows < "$catalog" || return 1
    candidates=("${!rows[@]}")
    while :; do
        if ((view_dirty)); then
            visible=()
            for i in "${candidates[@]}"; do
                name=${rows[i]%%$'\t'*}
                if [[ ${name,,} == *"$needle"* ]]; then visible+=("$i"); fi
            done
            count=${#visible[@]}
            view_dirty=0
        fi
        if ((offset >= count)); then offset=0; fi
        end=$((offset+200)); if ((end > count)); then end=$count; fi
        filter_label=Filter; [[ -z $active_dat ]] || filter_label='Clear filter'
        args=(filter "$filter_label (mark then press Download)" off)
        if ((offset)); then args+=(prev 'Previous page (mark then press Download)' off); fi
        for ((i=offset; i<end; i++)); do
            id=${visible[i]}
            mark=off; [[ ! ${selected[$id]+set} ]] || mark=on
            name=${rows[id]%%$'\t'*}
            [[ $name != --* ]] || name=" $name"
            args+=("$id" "$name" "$mark")
        done
        if ((end < count)); then args+=(next 'Next page (mark then press Download)' off); fi
        search_label=Search; [[ -z $query ]] || search_label='Clear search'
        rc=0
        picks=$(ui --ok-label Download --extra-button --extra-label "$search_label" \
            --help-button --help-label 'Select/Clear all' --help-tags --help-status \
            --cancel-label Back --separate-output --no-tags \
            --checklist "$label — $count files | ${#selected[@]} selected | Space: mark, Esc: back" 0 0 0 "${args[@]}") || rc=$?
        navigation=
        case $rc in
            0|2|3)
                if ((rc == 2)); then picks=${picks#*$'\n'}; fi
                local -A page=()
                for ((i=offset; i<end; i++)); do
                    id=${visible[i]}; page[$id]=1; unset 'selected[$id]'
                done
                while IFS= read -r id; do
                    case $id in
                        filter) navigation=filter ;;
                        prev|next) [[ $navigation == filter ]] || navigation=$id ;;
                        *) if [[ $id =~ ^(0|[1-9][0-9]{0,8})$ && ${page[$id]+set} ]]; then selected[$id]=1; fi ;;
                    esac
                done <<< "$picks" ;;
            *) break ;;
        esac
        case $rc in
            0)
                case $navigation in
                    filter)
                        if [[ -n $active_dat ]]; then
                            active_dat=; candidates=("${!rows[@]}")
                        else
                            picks=$(pick_dat "$dest") || continue
                            if ! stats=$(dat_filter "$picks" "$catalog" "$filtered" ids); then
                                ui --msgbox 'Cannot read this Logiqx DAT/fixdat file.' 8 62 || :
                                continue
                            fi
                            mapfile -t candidates < "$filtered" || return 1
                            active_dat=$picks
                            ui --msgbox "Matches: ${#candidates[@]} files.\n$stats" 9 74 || :
                        fi
                        offset=0; view_dirty=1 ;;
                    prev) if ((offset)); then offset=$((offset-200)); fi ;;
                    next) if ((end < count)); then offset=$end; fi ;;
                    *) menu_download_selected ;;
                esac ;;
            2) if ((${#selected[@]})); then selected=(); else for i in "${visible[@]}"; do selected[$i]=1; done; fi ;;
            3)
                if [[ -n $query ]]; then query=; else
                    picks=$(ui --title "$label" --inputbox 'Search by game name (case-insensitive)' 8 72) || continue
                    [[ -n $picks ]] || continue
                    query=$picks
                fi
                needle=${query,,}; offset=0; view_dirty=1 ;;
        esac
    done
)

main() {
    local tool
    for tool in curl jq dialog xmllint unzip 7zr stat sha1sum; do
        command -v "$tool" >/dev/null || { printf 'Missing dependency: %s\n' "$tool" >&2; return 1; }
    done
    state=/media/fat/Scripts/.config/igirr
    # Keep settings and cache from existing installs.
    if [[ ! -e $state && -d ${state}r ]]; then state=${state}r; fi
    umask 077
    session=$(mktemp -d /tmp/igirr.XXXXXX) || return 1
    trap 'rm -rf -- "$session"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM HUP
    mkdir -p -- "$state/cache" || return 1
    archive_session_load "$state/archive.cookies" "$session/cookies" || :
    menu_main
    return 0
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
