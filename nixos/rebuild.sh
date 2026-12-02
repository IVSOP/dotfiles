#!/usr/bin/env bash
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/scripts/common.sh"
select_target "$@"
if [[ "$target" == IVPC ]]; then
    # Fetch the locked private input with the invoking user's SSH credentials.
    nix flake prefetch --inputs-from "path:$config_dir" flake:herdr-mods
fi
sync_configuration
sudo nixos-rebuild switch --flake "path:/etc/nixos#$target"
