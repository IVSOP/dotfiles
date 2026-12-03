#!/usr/bin/env bash
set -euo pipefail

theme_dir="${XDG_CONFIG_HOME:-$HOME/.config}/rofi/current-theme"
theme_paths=$(rofi-themer-read 'rofi/*')
mapfile -t paths <<< "$theme_paths"
names=(dmenu-theme.rasi menu-theme.rasi network-manager.rasi network-manager.conf theme.rasi)
if [[ ${#paths[@]} -ne ${#names[@]} ]]; then
    exit 1
fi

for index in "${!names[@]}"; do
    path=${paths[index]}
    [[ -n $path ]] || continue
    [[ $path = /* ]] || path="$HOME/$path"
    [[ -f $path ]] || continue
    ln -srfT -- "$path" "$theme_dir/${names[index]}"
done
