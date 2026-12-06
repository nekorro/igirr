# Bash library: system registry and Archive.org catalog caches.

catalog_system() {
    local registry=${IGIRR_SYSTEMS:-${BASH_SOURCE[0]%/*}/../data/systems.tsv}
    awk -F '\t' -v id="$1" '$1 == id {print; found=1; exit} END {exit !found}' "$registry"
}

catalog_safe_path() {
    local p=$1
    [[ -n $p && $p != /* && $p != */ && $p != *\\* && $p != *:* && $p != *[[:cntrl:]]* &&
       /$p/ != *'/../'* && /$p/ != *'/./'* && /$p/ != *'//'* ]]
}

catalog_ni_url() {
    local session=$1 source=$2 metadata=$3 host dir rc=0
    archive_get "$session" https://archive.org/metadata/ni-roms "$metadata" || return $?
    host=$(jq -er '.d1 // .server | strings' "$metadata") || return 11
    dir=$(jq -er '.dir | strings' "$metadata") || return 11
    [[ $host =~ ^ia[0-9]+\.us\.archive\.org$ && $dir =~ ^/[0-9]+/items/ni-roms$ ]] || return 11
    printf 'https://%s/view_archive.php?archive=%s/roms/%s' "$host" "$dir" "$(archive_encode "$source")"
}

catalog_rom_ext='nes|sfc|smc|gb|gbc|gba|n64|z64|v64|md|gen|sms|gg|pce|ws|wsc|rom|bin|crt|d64|prg|t64|mx1|mx2|st|stx|a52|car|atr|xex|int|32x|min|sv|ngp|ngc|adf'

catalog_raw_rom() {
    [[ ${1,,} =~ \.($catalog_rom_ext)$ ]]
}

catalog_parse_ni() {
    LC_ALL=C grep -Eo 'href="(https:)?//archive\.org/download/ni-roms/roms/[^"/]+/[^"<>]+"' "$1" |
        LC_ALL=C awk -v ext="($catalog_rom_ext|zip|7z)" '
        function decode(s,    out,p,a,b,n) {
            while ((p=index(s,"%")) > 0) {
                out=out substr(s,1,p-1)
                if (length(s)<p+2) return ""
                a=index("0123456789ABCDEF",toupper(substr(s,p+1,1)))
                b=index("0123456789ABCDEF",toupper(substr(s,p+2,1)))
                n=(a-1)*16+b-1
                if (!a || !b || n<32 || n==127) return ""
                out=out sprintf("%c",n)
                s=substr(s,p+3)
            }
            return out s
        }
        {
            start=index($0,"/roms/")
            member=substr($0,start+6)
            member=substr(member,index(member,"/")+1)
            name=decode(substr(member,1,length(member)-1))
            path="/" name "/"
            if (name=="" || name ~ /[\\\\:[:cntrl:]]/ || index(path,"/../") || index(path,"/./") || index(path,"//")) next
            if (tolower(name) ~ ("[.]" ext "$")) printf "%s\t-\t-\n",name
        }'
}

catalog_parse_ia() {
    local rows=$1 name size sha
    while IFS=$'\t' read -r name size sha; do
        catalog_safe_path "$name" || continue
        case ${name,,} in *.chd|*.zip|*.7z)
            [[ $size =~ ^[0-9]+$ ]] || size=-
            [[ $sha =~ ^[a-fA-F0-9]{40}$ ]] || sha=-
            printf '%s\t%s\t%s\n' "$name" "$size" "${sha,,}"
            ;;
        esac
    done < "$rows"
}

catalog_refresh() (
    local session=$1 system=$2 cache=$3 row backend source url staging
    [[ $system =~ ^[A-Z0-9]+$ ]] || return 21
    row=$(catalog_system "$system") || return 21
    IFS=$'\t' read -r _ _ backend source _ <<< "$row"
    mkdir -p -- "$cache" || return 13
    staging=$(mktemp -d "$cache/.refresh.XXXXXX") || return 13
    trap 'rm -rf -- "$staging"' EXIT
    catalog_stage 'Fetching catalog'
    case $backend in
        ni)
            url=$(catalog_ni_url "$session" "$source" "$staging/metadata") || return $?
            archive_get "$session" "$url" "$staging/html" || return $?
            catalog_stage 'Processing catalog'
            catalog_parse_ni "$staging/html" > "$staging/rows" || return 13 ;;
        ia)
            [[ $source =~ ^[a-zA-Z0-9._-]+$ ]] || return 21
            archive_get "$session" "https://archive.org/metadata/$source" "$staging/metadata" || return $?
            catalog_stage 'Processing catalog'
            jq -r '.files[] | select(.name | type == "string")
                | select(.name | explode | all(. >= 32 and . != 127))
                | .name + "\t" + ((.size // "-") | tostring) + "\t" + ((.sha1 // "-") | tostring)' \
                "$staging/metadata" > "$staging/raw" || return 11
            catalog_parse_ia "$staging/raw" > "$staging/rows" || return 13 ;;
        *) return 21 ;;
    esac
    [[ -s $staging/rows ]] || return 11
    LC_ALL=C sort -u "$staging/rows" > "$staging/catalog" || return 13
    catalog_stage 'Saving catalog'
    mv -f -- "$staging/catalog" "$cache/$system.tsv" || return 13
)
