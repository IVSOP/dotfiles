#!/usr/bin/env bash
set -euo pipefail

runtime=${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is required}/hypr-monitor-ui
mkdir -p "$runtime"
exec 9>"$runtime/lock"
if ! flock -w 15 9; then
    printf 'Timed out waiting to update monitor UI\n' >&2
    exit 1
fi

if [[ $# -gt 0 ]]; then
    printf '%s\n' "$1" >"$runtime/primary-identity"
    : >"$runtime/monitor-change-pending"
fi
identity=$(cat "$runtime/primary-identity" 2>/dev/null || true)
if [[ -z $identity ]]; then
    identity=$(jq -r '.outputs[] | select(.enabled) | .match_key' \
        "$HOME/.config/hypr/monitor-profiles/profiles/ld1.json" | head -n 1)
fi
monitors=$(hyprctl -j monitors all)
monitor_state=$(jq -c '[.[] | select(.disabled == false) |
    [.name, .width, .height, .refreshRate, .scale, .transform, .x, .y, .mirrorOf]] | sort' <<<"$monitors")

# Wait until the full layout has been unchanged for two seconds before touching Waybar.
observed=$(cat "$runtime/monitor-observed" 2>/dev/null || true)
observed_at=${observed%%$'\n'*}
observed_state=${observed#*$'\n'}
now=$(date +%s%3N)
if [[ $# -gt 0 || $observed_state != "$monitor_state" || ! $observed_at =~ ^[0-9]+$ ]]; then
    printf '%s\n%s\n' "$now" "$monitor_state" >"$runtime/monitor-observed"
    exit 0
fi
if (( now - observed_at < 2000 )); then
    exit 0
fi
connector=$(jq -r --arg identity "$identity" '
    def hardware_key: [.make, .model, .serial] |
        map(select(. != null and . != "")) | join("|");
    # Mirrored outputs cannot host their own Waybar layer surface.
    def independent: .disabled == false and ((.mirrorOf // "none") | IN("none", ""));
    [.[] | select((.name == $identity or hardware_key == $identity or .serial == $identity)
        and independent) | .name][0] //
    [.[] | select(independent) | .name][0] // empty
' <<<"$monitors")
if [[ ! $connector =~ ^[a-zA-Z0-9._-]+$ ]]; then
    printf 'No active monitor found for the UI\n' >&2
    exit 1
fi

# XWayland can reorder outputs after a profile change or reconnect. Keep Wine
# and other X11 clients on the primary display selected by the profile.
xrandr_bin="${XDG_DATA_HOME:-$HOME/.local/share}/hypr-monitor-ui/xrandr/bin/xrandr"
if [[ ! -x $xrandr_bin ]]; then
    xrandr_bin=$(command -v xrandr || true)
fi
if [[ -n $xrandr_bin && -n ${DISPLAY:-} ]] &&
    x11_monitors=$("$xrandr_bin" --listactivemonitors 2>/dev/null) &&
    awk -v output="$connector" '$NF == output && $2 !~ /\*/ { found = 1 } END { exit !found }' <<<"$x11_monitors"; then
    "$xrandr_bin" --output "$connector" --primary >/dev/null 2>&1 || true
fi

target_state="v4 $connector $monitor_state"
restart=()
if [[ -f $runtime/monitor-change-pending ]] ||
    [[ $(cat "$runtime/waybar-target-state" 2>/dev/null || true) != "$target_state" ]]; then
    restart=(--restart)
fi

waybar_status=0
WAYBAR_RUNTIME_CONFIG="$runtime/waybar.jsonc" \
    "$HOME/.config/waybar/launch.sh" --output "$connector" "${restart[@]}" 9>&- || waybar_status=$?
if (( waybar_status == 0 && ${#restart[@]} > 0 )); then
    printf '%s\n' "$target_state" >"$runtime/waybar-target-state"
    command rm -f "$runtime/monitor-change-pending"
fi
DUNST_RUNTIME_DIR="$runtime" \
    "$HOME/.config/dunst/launch.sh" --output "$connector" --if-changed 9>&-
exit "$waybar_status"
