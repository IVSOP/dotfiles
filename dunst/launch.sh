#!/usr/bin/env bash
set -euo pipefail

monitor=
if_changed=false
while (( $# > 0 )); do
    case $1 in
        --output) monitor=${2:?--output requires a connector}; shift 2 ;;
        --if-changed) if_changed=true; shift ;;
        *) printf 'Unknown Dunst launch option: %s\n' "$1" >&2; exit 2 ;;
    esac
done

runtime=${DUNST_RUNTIME_DIR:-${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is required}/dunst}
mkdir -p "$runtime"
exec 9>"$runtime/dunst.lock"
flock -w 15 9
DUNST_RUNTIME_DIR="$runtime" "$HOME/.config/dunst/get-theme.sh" "$monitor" 9>&-

pending="$runtime/dunst-reload-pending"
shopt -s nullglob
dropins=("$HOME"/.config/dunst/dunstrc.d/*.conf)

if ! dunstctl debug >/dev/null 2>&1; then
    : >"$pending"
    dunst -conf "$runtime/dunstrc" 9>&- >"$runtime/dunst.log" 2>&1 &
fi
if [[ $if_changed == true && ! -f $pending ]]; then
    exit 0
fi

# Reload the generated theme and the original drop-ins without replacing the
# running notification daemon.
for attempt in 1 2 3 4 5; do
    if dunstctl reload "$runtime/dunstrc" "${dropins[@]}" \
        >>"$runtime/dunst.log" 2>&1; then
        command rm -f "$pending"
        exit 0
    fi
    sleep 0.2
done
exit 1
