# Read-only folder navigation. Numeric row IDs keep paths out of the result protocol.
pick_dat() (
    local dir=$1 entry index focus= i label offset=0 end count
    local -a browser_labels paths items default
    unset GLOBIGNORE
    shopt -s nullglob dotglob
    while [[ ! -d $dir || ! -x $dir || ! -r $dir ]]; do
        dir=${dir%/}; dir=${dir%/*}; [[ -n $dir ]] || dir=/
        if [[ $dir == / && ( ! -r / || ! -x / ) ]]; then return 1; fi
    done
    cd -P -- "$dir" || return 1
    while :; do
        dir=$PWD; paths=(); browser_labels=(); items=(); default=()
        if [[ $dir != / ]]; then paths+=(..); browser_labels+=(../); fi
        for entry in *; do
            if [[ -d $entry ]]; then paths+=("./$entry"); browser_labels+=("$entry/"); fi
        done
        for entry in *; do
            if [[ -f $entry && $entry != *[[:cntrl:]]* ]]; then paths+=("$dir/$entry"); browser_labels+=("$entry"); fi
        done
        count=${#paths[@]}
        if ((offset >= count)); then offset=0; fi
        end=$((offset+200)); if ((end > count)); then end=$count; fi
        if ((offset)); then items+=(prev 'Previous page'); fi
        for ((i=offset; i<end; i++)); do
            label=${browser_labels[i]//[[:cntrl:]]/?}
            [[ $label != --* ]] || label=" $label"
            items+=("$i" "$label")
        done
        if ((end < count)); then items+=(next 'Next page'); fi
        ((${#items[@]})) || items=(empty 'Empty folder')
        [[ -z $focus ]] || default=(--default-item "$focus")
        index=$(ui "${default[@]}" --no-tags --ok-label Open --cancel-label Back \
            --menu "DAT/fixdat: ${dir//[[:cntrl:]]/?}" 0 0 0 "${items[@]}") || return 1
        case $index in
            prev) if ((offset)); then offset=$((offset-200)); focus=; fi; continue ;;
            next) if ((end<count)); then offset=$end; focus=; fi; continue ;;
        esac
        [[ $index =~ ^(0|[1-9][0-9]{0,8})$ ]] && ((index>=offset && index<end)) || continue
        entry=${paths[index]}; focus=$index
        if [[ -d $entry ]]; then
            if cd -P -- "$entry" 2>/dev/null; then focus=; offset=0; fi
        elif [[ -f $entry ]]; then
            printf '%s\n' "${dir%/}/${entry##*/}"
            return 0
        fi
    done
)
