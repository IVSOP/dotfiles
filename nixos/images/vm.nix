{ dotfilesRepo, dotfilesUrl }:

let
  flake = builtins.getFlake "path:${toString ../.}";
  vm = flake.nixosConfigurations.VM.extendModules {
    modules = [
      {
        _module.args.vmDotfiles = {
          repo = builtins.storePath dotfilesRepo;
          url = dotfilesUrl;
        };
      }
    ];
  };
  inherit (vm) pkgs;
  system = vm.config.system.build.toplevel;
  closure = pkgs.closureInfo { rootPaths = [ system ]; };
in
pkgs.runCommand "nixos-vm-image"
  {
    nativeBuildInputs = [
      pkgs.e2fsprogs
      pkgs.nix
      pkgs.qemu-utils
    ];
  }
  ''
    set -o pipefail
    mkdir -p "$out" root/nix/{store,var/nix/profiles}
    NIX_STATE_DIR="$PWD/root/nix/var/nix" nix-store --load-db < ${closure}/registration
    ln -s ${system} root/nix/var/nix/profiles/system

    truncate -s ${toString vm.config.virtualisation.diskSize}M nixos.raw
    tar --sort=name --owner=0 --group=0 -cf - -C root . |
      mkfs.ext4 -q -F -L nixos -m 0 -d - nixos.raw
    qemu-img convert -q -f raw -O qcow2 nixos.raw "$out/nixos.qcow2"

    substitute ${../vm/virt-manager.xml} "$out/virt-manager.xml" \
      --subst-var-by system ${system} \
      --subst-var-by commandLine "$(cat ${system}/kernel-params) init=${system}/init" \
      --subst-var-by virtiofsd ${pkgs.lib.getExe pkgs.virtiofsd}
    ln -s ${system} "$out/system"
  ''
