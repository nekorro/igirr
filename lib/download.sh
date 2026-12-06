# Bash library: verified downloads staged on the destination filesystem.

download_encode_path() {
    local remaining=$1
    while [[ $remaining == */* ]]; do
        archive_encode "${remaining%%/*}"
        printf '/'
        remaining=${remaining#*/}
    done
    archive_encode "$remaining"
}

download_directory() {
    local dir=$1 remaining=$2 part
    while [[ -n $remaining ]]; do
        part=${remaining%%/*}; dir+=/$part
        [[ ! -L $dir ]] || return 21
        if [[ ! -d $dir ]]; then mkdir -- "$dir" || [[ -d $dir && ! -L $dir ]] || return 13; fi
        [[ $remaining == */* ]] || break
        remaining=${remaining#*/}
    done
}

download_zip_members() {
    local payload=$1 work=$2
    unzip -tqq "$payload" </dev/null >/dev/null 2>&1 || return 21
    LC_ALL=C unzip -Z -l "$payload" > "$work/details" || return 21
    LC_ALL=C unzip -Z -1 "$payload" > "$work/list" || return 21
    LC_ALL=C awk '
        NR==FNR {if ($1 ~ /^[-d]/ && $2 ~ /^[0-9]+\.[0-9]+$/) normal++;
                   else if ($1 ~ /^[lpsbc]/ && $2 ~ /^[0-9]+\.[0-9]+$/) bad++; next}
        END {if(bad || !normal || normal != FNR) exit 1}' "$work/details" "$work/list" || return 21
}

download_7z_members() {
    local payload=$1 work=$2
    7zr t "$payload" </dev/null >/dev/null 2>&1 || return 21
    LC_ALL=C 7zr l -slt -ba "$payload" </dev/null > "$work/details" || return 21
    LC_ALL=C awk '
        /^Path = / {path=substr($0,8); folder=0}
        /^Folder = \+$/ {folder=1}
        /^(Symbolic Link|Hard Link|Alternate Stream) = / {bad=1}
        /^Attributes = / {if ($3 ~ /^D/ || $4 ~ /^d/) folder=1; if ($4 ~ /^l/ || $3 ~ /^l/) bad=1}
        /^$/ && length(path) {printf "%s%s\n",path,(folder ? "/" : ""); path=""}
        END {if(length(path)) printf "%s%s\n",path,(folder ? "/" : ""); if(bad) exit 1}' \
        "$work/details" > "$work/list" || return 21
}

download_unpack() {
    local payload=$1 work=$2 kind=$3 member relative stage root=$2/files
    local -A seen=()
    mkdir -- "$root" || return 13
    case $kind in zip) download_zip_members "$payload" "$work" || return $? ;; 7z) download_7z_members "$payload" "$work" || return $? ;; esac
    while IFS= read -r member; do
        relative=${member%/}
        catalog_safe_path "$relative" || return 21
        [[ $relative != *\** && $relative != *\?* && $relative != *\[* && $relative != -* ]] || return 21
        [[ $member == */ ]] && continue
        [[ ! ${seen[${relative,,}]+exists} ]] || return 21
        seen[${relative,,}]=1
        if [[ $relative == */* ]]; then download_directory "$root" "${relative%/*}" || return $?; fi
        stage=$root/$relative
        case $kind in
            zip) unzip -p "$payload" "$member" </dev/null > "$stage" 2>/dev/null || return 21 ;;
            7z) 7zr x -so -spd "$payload" "$member" </dev/null > "$stage" 2>/dev/null || return 21 ;;
        esac
        [[ -s $stage ]] || return 21
        printf '%s\n' "$relative" >> "$work/publish" || return 13
    done < "$work/list"
    [[ -s $work/publish ]] || return 21
}

download_row() (
    local session=$1 system=$2 row=$3 dest=$4 registry backend source path size sha work url rc member parent
    local downloaded=0 prefix= title magic source_parent=
    registry=$(catalog_system "$system") || return 21
    IFS=$'\t' read -r _ _ backend source _ <<< "$registry"
    IFS=$'\t' read -r path size sha <<< "$row"
    catalog_safe_path "$path" || return 21
    [[ $dest == /* && ! -L $dest ]] || return 21
    mkdir -p -- "$dest" || return 13
    work=$(mktemp -d "$dest/.igirr.XXXXXX") || return 13
    trap 'rm -rf -- "$work"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM HUP
    case $backend in
        ni) url=$(catalog_ni_url "$session" "$source" "$work/metadata") || return $?
            url+="&file=$(archive_encode "$path")" ;;
        ia) url="https://archive.org/download/$source/$(download_encode_path "$path")" ;;
        *) return 21 ;;
    esac
    archive_get "$session" "$url" "$work/payload" "$size" || return $?
    progress_update "${progress_percent:-0}" "${progress_item:-$path} — checking file"
    [[ -s $work/payload ]] || return 21
    if [[ $size =~ ^[0-9]+$ ]]; then [[ $(stat -c %s -- "$work/payload") == "$size" ]] || return 21; fi
    if [[ $sha =~ ^[a-fA-F0-9]{40}$ ]]; then
        rc=$(sha1sum -- "$work/payload") || return 13
        [[ ${rc%% *} == "${sha,,}" ]] || return 21
    fi
    title=${path##*/}
    if [[ $backend == ia && $system != AO486 ]]; then
        [[ $path != */* ]] || source_parent=${path%/*}/
        title=${title%.*}
        if [[ ${path,,} == *.chd ]]; then title=${title%% \(Disc\ *}; fi
        prefix=$source_parent$title/
    fi
    case ${path,,} in
        *.zip) download_unpack "$work/payload" "$work" zip || return $? ;;
        *.7z) download_unpack "$work/payload" "$work" 7z || return $? ;;
        *.chd)
            [[ $(head -c 8 "$work/payload") == MComprHD ]] || return 21
            mkdir -- "$work/files" || return 13
            member=${path##*/}
            mv -- "$work/payload" "$work/files/$member" || return 13
            printf '%s\n' "$member" > "$work/publish" || return 13 ;;
        *)
            [[ $backend == ni ]] && catalog_raw_rom "$path" || return 21
            magic=$(LC_ALL=C head -c 64 "$work/payload" | LC_ALL=C tr -cd '\11\12\15\32\40-\176')
            case ${magic,,} in *'<!doctype html'*|*'<html'*|*'<?xml'*) return 21 ;; esac
            if [[ ${path,,} == *.nes ]]; then
                [[ $(head -c 4 "$work/payload" | od -An -tx1 | tr -d ' \n') == 4e45531a ]] || return 21
            fi
            mkdir -- "$work/files" || return 13
            if [[ $path == */* ]]; then download_directory "$work/files" "${path%/*}" || return $?; fi
            mv -- "$work/payload" "$work/files/$path" || return 13
            printf '%s\n' "$path" > "$work/publish" || return 13 ;;
    esac
    while IFS= read -r member; do
        catalog_safe_path "$prefix$member" || return 21
        if [[ $system == AO486 ]]; then
            case ${member,,} in '_dos games/'*.mgl|games/ao486/*) ;; *) return 21 ;; esac
        fi
    done < "$work/publish"
    while IFS= read -r member; do
        parent=$prefix$member
        [[ -e $dest/$parent || -L $dest/$parent ]] && continue
        if [[ $parent == */* ]]; then
            download_directory "$dest" "${parent%/*}" || return $?
        fi
        mv -nT -- "$work/files/$member" "$dest/$parent" || return 13
        if [[ ! -e $work/files/$member ]]; then downloaded=1; fi
    done < "$work/publish"
    ((downloaded)) || return 20
)
