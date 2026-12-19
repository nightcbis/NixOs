#!/usr/bin/env bash
# Read literal colors only. Never evaluate repository code in the running shell.
set -euo pipefail
sourceFile="$HOME/Git/NixOs/homemanager/modules/theme.nix"
file=$sourceFile
mode=$1
shift
if [[ $mode == read ]]; then
    [[ -f $file ]] || file="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell-theme.nix"
    output=/dev/stdout
elif [[ $mode == save && -f $file && ! -L $file ]]; then
    # Keep comments and formatting. Compare against the version the editor read.
    exec 9<"$(dirname "$file")"
    flock -x 9
    output=$(mktemp "$file.XXXXXX")
    trap 'rm -f -- "$output"' EXIT
else
    exit 2
fi

gawk -v mode="$mode" '
    BEGIN {
        for (i=1; i<ARGC-1; ++i) {
            split(ARGV[i], a, ":")
            old[a[1]]=a[2]
            newColor[a[1]]=a[3]
            delete ARGV[i]
        }
    }
    match($0, /^[[:space:]]*([[:alnum:]_]+)[[:space:]]*=[[:space:]]*"(#[0-9a-fA-F]{6})";[[:space:]]*(#.*)?$/, m) {
        key=m[1]
        if (key in old) {
            if (++seen[key] != 1) bad=1
            if (mode=="read") print key "=" m[2]
            else {
                if (old[key]!=m[2] || newColor[key] !~ /^#[0-9a-fA-F]{6}$/) bad=1
                sub(/#[0-9a-fA-F]{6}/,newColor[key])
            }
        }
    }
    mode=="save" {print}
    END {for (k in old) if (!seen[k]) bad=1; if (bad) exit 3}
' "$@" "$file" > "$output"

if [[ $mode == save ]]; then
    chmod --reference="$file" "$output"
    mv -f -- "$output" "$sourceFile"
fi
