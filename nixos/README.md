# NixOS machines

Personal NixOS configurations for a Hyprland laptop and desktop, two servers,
and a disposable VM. [flake.nix](flake.nix) defines the hosts and installer images.

| Flake target | Machine | Setup guide |
| --- | --- | --- |
| [ivX13](hosts/ivX13/default.nix) | Laptop | [PC installation](INSTALL.md) |
| [IVPC](hosts/IVPC/default.nix) | Desktop | [PC installation](INSTALL.md) |
| [server](hosts/server/default.nix) | x86 server | [Server setup](SERVER.md) |
| [rock-server](hosts/rock-server/default.nix) | Radxa ROCK 4C+ | [SD image and setup](radxa/SERVER.md) |
| [VM](hosts/VM/default.nix) | QEMU/KVM guest | [VM setup and updates](vm/README.md) |

## Layout

- [hosts/](hosts/) contains per-machine settings.
- [profiles/](profiles/) and [modules/](modules/) contain shared configuration.
- [images/](images/) contains the PC installer, Radxa SD card, and VM image definitions.

## Maintenance

Run these scripts as your normal user on the laptop, desktop, or x86 server.
They select the configuration by hostname and accept an optional target argument.

- [./rebuild.sh](rebuild.sh) formats the local Nix files, copies the configuration to `/etc/nixos`, and applies it.
  If the formatter is missing, the first rebuild installs it and formatting starts on the next run.
- [./update.sh](update.sh) updates unpinned inputs and tracked sources, rebuilds, and refreshes Rust toolchains.
- [./gc.sh](gc.sh) deletes old generations, collects garbage, and refreshes the boot menu.

Run [./scripts/pins.sh](scripts/pins.sh) to list manually pinned packages, including Codex CLI.
To bump Codex, update its version and upstream release checksums in [pins.nix](pins.nix).
