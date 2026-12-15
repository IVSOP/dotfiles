{
  lib,
  pkgs,
  modulesPath,
  ...
}:

{
  imports = [
    ../modules/codex.nix
    "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix"
  ];

  services.bootvine.enable = lib.mkDefault true;

  nixpkgs.config.allowUnfree = true; # claude-code

  environment.systemPackages = with pkgs; [
    # ─ Editor / shell ─
    neovim
    zsh
    tmux

    # ─ Search / nav ─
    ripgrep
    fzf
    fd
    eza
    bat
    tree

    # ─ Git ─
    git

    # ─ AI CLIs ─
    claude-code
    codex

    # ─ Network ─
    dnsutils # dig, nslookup, host, nsupdate
    doggo # Modern DNS client with DoH and DoT support
    curl
    wget
    rsync

    # ─ System info / monitoring ─
    htop
    btop
    smartmontools
    lsof
    pciutils
    usbutils

    # ─ Disk / recovery ─
    duf
    testdisk
    ddrescue
    gptfdisk

    # ─ Misc ─
    unzip
    file
    jq
    age
  ];
}
