settings_folder_valid() {
    [[ $1 == /* && $1 != *[[:cntrl:]]* && ! -L $1 && ( ! -e $1 || -d $1 ) ]]
}

roms_folder() {
    local file=$1/folders/$2 path
    if [[ $2 =~ ^[A-Z0-9]+$ && -f $file ]]; then
        IFS= read -r path < "$file" && settings_folder_valid "$path" && { printf '%s\n' "$path"; return; }
    fi
    printf '%s\n' "$3"
}

save_roms_folder() (
    local dir=$1/folders id=$2 path=$3 tmp
    [[ $id =~ ^[A-Z0-9]+$ ]] && settings_folder_valid "$path" || return 1
    while [[ $path != / && $path == */ ]]; do path=${path%/}; done
    umask 077
    mkdir -p -- "$dir" || return 1
    tmp=$(mktemp "$dir/.folder.XXXXXX") || return 1
    trap 'rm -f -- "$tmp"' EXIT
    printf '%s\n' "$path" > "$tmp" && mv -fT -- "$tmp" "$dir/$id"
)

# Only copy a known cookie-jar format. Never execute it as shell code.
archive_session_load() (
    umask 077
    local source=$1 target=$2 tmp
    [[ -f $source && ! -L $source ]] || return 1
    tmp=$(mktemp "${target%/*}/.cookies.XXXXXX") || return 1
    trap 'rm -f -- "$tmp"' EXIT
    cp -- "$source" "$tmp" || return 1
    LC_ALL=C awk -F '\t' '
        NR == 1 {if ($0 != "# Netscape HTTP Cookie File") bad=1; next}
        NF != 7 || $1 != ".archive.org" || $2 != "TRUE" || $3 != "/" || $4 != "TRUE" || $5 != "0" {bad=1; next}
        $7 !~ /^[!-~]+$/ || $7 ~ /[;,]/ {bad=1; next}
        {seen[$6]++; count++}
        END {exit (bad || count != 2 || seen["logged-in-user"] != 1 || seen["logged-in-sig"] != 1)}
    ' "$tmp" || return 1
    mv -fT -- "$tmp" "$target"
)

archive_session_forget() {
    rm -f -- "$state/archive.cookies" "$session/cookies"
}
