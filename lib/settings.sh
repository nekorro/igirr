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
