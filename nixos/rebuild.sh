#!/usr/bin/env bash
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/scripts/common.sh"
select_target "$@"
sync_configuration
exec nixos-rebuild switch --sudo --flake "path:/etc/nixos#$target"

