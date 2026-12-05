#!/usr/bin/env bash
set -euo pipefail

runtime=${DUNST_RUNTIME_DIR:-${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is required}/dunst}
mkdir -p "$runtime"

monitor=${1:-}
if [[ -z $monitor ]]; then
    if [[ -n ${SWAYSOCK:-} ]] && command -v swaymsg >/dev/null 2>&1; then
        monitor=$(swaymsg -t get_outputs -r 2>/dev/null | jq -r '
            [.[] | select(.active == true)] |
            ([.[] | select(.focused == true)][0] // .[0]).name // empty
        ' 2>/dev/null || true)
    elif command -v xrandr >/dev/null 2>&1; then
        monitor=$(xrandr --query 2>/dev/null | awk '
            / connected primary / { print $1; found = 1; exit }
            / connected/ && first == "" { first = $1 }
            END { if (!found && first != "") print first }
        ' || true)
    fi
    [[ $monitor =~ ^[a-zA-Z0-9._-]+$ ]] || monitor=0
elif [[ ! $monitor =~ ^[a-zA-Z0-9._-]+$ ]]; then
    printf 'Invalid Dunst output: %s\n' "$monitor" >&2
    exit 2
fi

source_path=$(rofi-themer-read dunst 2>/dev/null || true)
if [[ $source_path = /* && -f $source_path ]]; then
    source_config=$source_path
elif [[ -f $HOME/$source_path ]]; then
    source_config=$HOME/$source_path
else
    source_config=$HOME/.config/dunst/dunstrc
    [[ -f $source_config ]] || source_config=$HOME/.config/dunst/themes/dunstrc-blue
fi

temp=$(mktemp "$runtime/dunstrc.XXXXXX")
trap 'command rm -f -- "$temp"' EXIT
sed "s/MONITOR_NAME/$monitor/g" "$source_config" >"$temp"
if ! cmp -s "$temp" "$runtime/dunstrc"; then
    : >"$runtime/dunst-reload-pending"
    mv -f "$temp" "$runtime/dunstrc"
fi
