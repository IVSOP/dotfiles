#!/usr/bin/env bash
set -euo pipefail

monitor=
restart=false
while (( $# > 0 )); do
    case $1 in
        --output) monitor=${2:?--output requires a connector}; shift 2 ;;
        --restart) restart=true; shift ;;
        *) printf 'Unknown Waybar launch option: %s\n' "$1" >&2; exit 2 ;;
    esac
done

if [[ -z $monitor ]]; then
    if command -v swaymsg >/dev/null 2>&1; then
        monitor=$(swaymsg -t get_outputs -r 2>/dev/null | jq -r '
            [.[] | select(.active == true)] |
            ([.[] | select(.focused == true)][0] // .[0]).name // empty
        ' 2>/dev/null || true)
    fi
    [[ $monitor =~ ^[a-zA-Z0-9._-]+$ ]] || monitor=eDP-1
elif [[ ! $monitor =~ ^[a-zA-Z0-9._-]+$ ]]; then
    printf 'Invalid Waybar output: %s\n' "$monitor" >&2
    exit 2
fi

runtime_config=${WAYBAR_RUNTIME_CONFIG:-${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is required}/waybar/config.jsonc}
runtime=${runtime_config%/*}
mkdir -p "$runtime"
exec 9>"$runtime/waybar.lock"
flock -w 15 9

mapfile -t themes < <(rofi-themer-read waybar 2>/dev/null || true)
resolve_theme() {
    local path=$1 fallback=$2
    if [[ $path = /* && -f $path ]]; then
        printf '%s\n' "$path"
    elif [[ -f $HOME/$path ]]; then
        printf '%s\n' "$HOME/$path"
    else
        printf '%s\n' "$fallback"
    fi
}
config_dir="$HOME/.config/waybar"
config_fallback="$config_dir/config.jsonc"
style_fallback="$config_dir/style.css"
[[ -f $config_fallback ]] || config_fallback="$config_dir/themes/blue.jsonc"
[[ -f $style_fallback ]] || style_fallback="$config_dir/themes/blue.css"
source_config=$(resolve_theme "${themes[0]:-}" "$config_fallback")
source_style=$(resolve_theme "${themes[1]:-}" "$style_fallback")

config_temp=$(mktemp "$runtime_config.XXXXXX")
style_temp=
trap 'command rm -f -- "$config_temp" ${style_temp:+"$style_temp"}' EXIT
style_temp=$(mktemp "$runtime/style.css.XXXXXX")
sed "s/MONITOR_NAME/$monitor/g" "$source_config" >"$config_temp"
cp "$source_style" "$style_temp"

changed=false
if ! cmp -s "$config_temp" "$runtime_config"; then
    mv -f "$config_temp" "$runtime_config"
    changed=true
fi
if ! cmp -s "$style_temp" "$runtime/style.css"; then
    mv -f "$style_temp" "$runtime/style.css"
    changed=true
fi

running_waybar=$(pgrep -af '^waybar([[:space:]]|$)' || true)
owned_waybar=()
while read -r pid command; do
    if [[ " $command " == *" -c $runtime_config "* ]]; then
        owned_waybar+=("$pid")
    fi
done <<<"$running_waybar"

start_waybar() {
    printf '%(%F %T)T Waybar %s on %s\n' -1 "$1" "$monitor" >>"$runtime/waybar.log"
    waybar -c "$runtime_config" -s "$runtime/style.css" 9>&- \
        >>"$runtime/waybar.log" 2>&1 &
}

if (( ${#owned_waybar[@]} == 0 )); then
    if [[ -z $running_waybar || -n ${WAYBAR_RUNTIME_CONFIG:-} ]]; then
        start_waybar start
    fi
elif [[ $restart == true ]]; then
    for pid in "${owned_waybar[@]}"; do kill -TERM "$pid" 2>/dev/null || true; done
    for ((attempt=0; attempt<10; attempt++)); do
        still_running=false
        for pid in "${owned_waybar[@]}"; do
            if kill -0 "$pid" 2>/dev/null; then still_running=true; fi
        done
        if [[ $still_running == false ]]; then break; fi
        sleep 0.1
    done
    for pid in "${owned_waybar[@]}"; do
        if kill -0 "$pid" 2>/dev/null; then kill -KILL "$pid" 2>/dev/null || true; fi
    done
    start_waybar restart
elif [[ $changed == true ]]; then
    for pid in "${owned_waybar[@]}"; do kill -USR2 "$pid" 2>/dev/null || true; done
fi
