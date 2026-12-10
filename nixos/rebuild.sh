#!/usr/bin/env bash
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/scripts/common.sh"
select_target "$@"
if command -v treefmt >/dev/null; then
    treefmt --tree-root "$config_dir"
fi
sync_configuration
exec nixos-rebuild switch --sudo --flake "path:/etc/nixos#$target"

