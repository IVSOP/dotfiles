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
in
vm.config.system.build.images.qemu-efi
