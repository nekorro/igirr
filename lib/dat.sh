# Bash library: filter a catalog with a Logiqx DAT without altering the cache.
# Pass ids as the fourth argument to output zero-based catalog row IDs instead.
dat_filter() (
    local dat=$1 catalog=$2 output=$3 mode=${4:-rows} staging
    [[ -f $dat && -f $catalog ]] || return 21
    staging=$(mktemp -d "${output%/*}/.dat.XXXXXX") || return 13
    trap 'rm -rf -- "$staging"' EXIT
    set -o pipefail
    xmllint --nonet --xpath '/datafile' "$dat" 2>/dev/null |
        xmllint --nonet --format --encode UTF-8 - > "$staging/formatted" 2>/dev/null || return 21
    LC_ALL=C awk -F '\t' -v result="$staging/rows" -v mode="$mode" '
        function escape(s) {gsub(/&/,"\\&amp;",s);gsub(/"/,"\\&quot;",s);gsub(/</,"\\&lt;",s);gsub(/>/,"\\&gt;",s);return s}
        function stem(s) {sub(/^.*\//,"",s);sub(/\.(zip|7z|nes|sfc|smc|gb|gbc|gba|n64|z64|v64|md|gen|sms|gg|pce|ws|wsc|rom|bin|crt|d64|prg|t64|mx1|mx2|st|stx|a52|car|atr|xex|int|32x|min|sv|ngp|ngc|adf|chd)$/,"",s);return s}
        function member(s, k,idx) {
            n++; k=s; idx=exact[k]; if (!idx) {k=stem(s); if (count[k]>1) {amb++;return};idx=base[k]}
            if (idx && !used[idx]) {hit++;pending[n]=idx;used[idx]=1}
        }
        function finish(j) {
            if (amb) ambiguous++; else if (!hit) missing++; else if (hit!=n) incomplete++;
            else {matched++;for(j=1;j<=n;j++) selected[pending[j]]=1}
            for(j in pending) delete pending[j]; for(j in used) delete used[j]; n=hit=amb=inside=0
        }
        FILENAME==ARGV[1] {i++; rows[i]=$0; k=escape($1); exact[k]=i; k=stem(k);count[k]++;base[k]=i;next}
        /^[[:space:]]*<(game|machine)([[:space:]]|>)/ {inside=1; next}
        /^[[:space:]]*<\/(game|machine)>/ {if (inside && n) finish(); inside=0; next}
        inside && /^[[:space:]]*<(rom|disk)[[:space:]]/ && match($0,/[[:space:]]name="[^"]*"/) {s=substr($0,RSTART,RLENGTH);sub(/^[[:space:]]+name="/,"",s);sub(/"$/,"",s);member(s)}
        END {for(j=1;j<=i;j++) if (selected[j]) print (mode=="ids" ? j-1 : rows[j]) >> result;
             printf "Matched: %d; missing: %d; ambiguous: %d; incomplete: %d\n",matched,missing,ambiguous,incomplete}
    ' "$catalog" "$staging/formatted" > "$staging/stats" || return 21
    [[ -e $staging/rows ]] || : > "$staging/rows"
    mv -f -- "$staging/rows" "$output" || return 13
    printf '%s\n' "$(<"$staging/stats")"
)
