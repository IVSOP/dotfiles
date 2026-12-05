#!/usr/bin/env bash
set -euo pipefail

vm_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$vm_dir/../scripts/common.sh"

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    printf 'Usage: %s [out-link]\nFetch the latest dotfiles and build the VM disk and libvirt XML. Default output link: %s/result-vm\n' "${0##*/}" "$vm_dir"
    exit 0
fi
if [[ $# -gt 1 ]]; then
    printf 'Usage: %s [out-link]\n' "${0##*/}" >&2
    exit 1
fi

dotfiles_url=https://github.com/IVSOP/dotfiles.git
# Keep Git metadata so the image can seed a real checkout offline.
dotfiles_repo=$(GIT_TERMINAL_PROMPT=0 PRINT_PATH=1 \
    nix run --inputs-from "path:$config_dir" nixpkgs#nix-prefetch-git -- \
        --url "$dotfiles_url" --rev refs/heads/main --branch-name main --leave-dotGit |
    tail -n 1)

nix build --impure \
    --out-link "${1:-$vm_dir/result-vm}" \
    --file "$config_dir/images/vm.nix" \
    --argstr dotfilesRepo "$dotfiles_repo" \
    --argstr dotfilesUrl "$dotfiles_url"
