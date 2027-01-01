# Shared shell, CLI tools, and system defaults for the desktop, laptop, and server.
{
  lib,
  pkgs,
  inputs,
  ...
}:

{
  imports = [
    ../modules/codex.nix
    ../modules/docker-logging.nix
    ../modules/secure-boot.nix

    # Apply to all LUKS mappings, including those in generated hardware configs.
    # Discards expose unused block locations; devices can opt out with false.
    {
      options.boot.initrd.luks.devices = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            config.allowDiscards = lib.mkDefault true;
          }
        );
      };
    }
  ];

  services.bootvine.enable = lib.mkDefault true;

  # LocalSend uses UDP for discovery and TCP for transfers.
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];

  services.fstrim = {
    enable = lib.mkDefault true;
    interval = lib.mkDefault "weekly";
  };

  # Include removable drives in the existing weekly TRIM job.
  systemd.services.fstrim.serviceConfig.ExecStart = lib.mkForce [
    ""
    "${pkgs.util-linux}/sbin/fstrim --all --verbose --quiet-unsupported"
  ];

  # This enclosure advertises UNMAP but not LBPME, leaving discard disabled.
  # Limit requests to its reported maximum, rounded down to a 4 KiB boundary.
  services.udev.extraRules = ''
    ACTION=="add|change", SUBSYSTEM=="scsi_disk", ATTRS{idVendor}=="152d", ATTRS{idProduct}=="0583", ATTRS{serial}=="DD564198838A1", ATTR{provisioning_mode}="unmap"
    ACTION=="add|change", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", ATTRS{idVendor}=="152d", ATTRS{idProduct}=="0583", ATTRS{serial}=="DD564198838A1", ATTR{queue/discard_max_bytes}!="0", ATTR{queue/discard_max_bytes}="33550336"
  '';

  # This NTFS3 driver also requires the discard mount option for fstrim.
  # This enables discard on deletion as well as the weekly TRIM job.
  services.udisks2.settings."mount_options.conf"."/dev/disk/by-uuid/373583FA59E52445" = {
    ntfs_drivers = "ntfs3";
    "ntfs:ntfs3_defaults" = "uid=$UID,gid=$GID,discard";
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  # ── System tuning ────────────────────────────────────────────────────
  boot.tmp.useTmpfs = true;
  boot.kernel.sysctl."vm.swappiness" = 1;
  services.journald.settings.Journal.SystemMaxUse = "100M";

  # ── Time / Locale ────────────────────────────────────────────────────
  time.timeZone = "Europe/Lisbon";
  i18n.defaultLocale = "en_US.UTF-8";

  # ── Nix settings ─────────────────────────────────────────────────────
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nixpkgs.config.allowUnfree = true;
  # Include the hash so Nix treats the registry entry as locked and caches evals.
  nix.registry.nixpkgs.to = {
    type = "path";
    path = inputs.nixpkgs.outPath;
    narHash = inputs.nixpkgs.narHash;
  };

  # ssh-agent as a systemd user service, socket at $XDG_RUNTIME_DIR/ssh-agent.
  # Replaces the hand-rolled ssh-agent block that used to live in .zshrc:
  # this starts before the session, so graphical launches (hyprland keybinds,
  # .desktop entries) get SSH_AUTH_SOCK too, not just interactive shells.
  programs.ssh.startAgent = true;
  programs.ssh.agentTimeout = "3h";

  # The available hybrid key exchanges still use X25519 or P-256.
  services.openssh = {
    hostKeys = [
      {
        type = "mldsa87-p384";
        path = "/etc/ssh/ssh_host_mldsa87_p384_key";
      }
    ];
    settings = {
      HostKeyAlgorithms = "ssh-mldsa87-p384";
      PubkeyAcceptedAlgorithms = "ssh-mldsa87-p384";
      KexAlgorithms = [
        "ecdh-sha2-nistp384"
        "ecdh-sha2-nistp521"
      ];
    };
  };

  # ── Shell ─────────────────────────────────────────────────────────────
  programs.zsh.enable = true;

  environment.variables.EDITOR = "nvim";

  # CLI tools used by the shell, shared by all x86 hosts.
  environment.systemPackages = with pkgs; [
    # ─ CLI essentials ─
    neovim
    delta
    tmux
    zellij
    wget
    curl
    yt-dlp
    openssl
    apacheHttpd # htpasswd
    unzip
    zip
    file
    tree
    man-pages
    usbutils # lsusb
    pciutils # lspci
    efibootmgr

    # ─ CLI tools ─
    eza
    bat
    fzf
    ripgrep
    fd
    jq
    pv
    zstd
    age
    gum
    chafa
    rsync
    nixfmt-tree
    immich-cli
    (callPackage ../modules/localsend-cli.nix { })
    psmisc
    stress
    gdu
    inputs.backup-parser.packages.${pkgs.stdenv.hostPlatform.system}.default
    duf
    nethogs
    lazygit
    lazydocker
    herdr-core
    claude-code
    codex
    yazi
    fend
    tldr
    gnupg
    sshfs
    netcat-openbsd
    w3m
  ];

  # ── Git ──────────────────────────────────────────────────────────────
  programs.git = {
    enable = true;
    lfs.enable = true;
    config = {
      user = {
        name = "Ivan Ribeiro";
        email = "ivan.ribeiro09s@gmail.com";
      };
      core = {
        editor = lib.mkDefault "nvim";
        pager = "bat";
      };
      interactive.diffFilter = "delta --color-only";
      delta = {
        navigate = true;
        dark = true;
      };
      merge.conflictstyle = "zdiff3";
      init.defaultBranch = "master";
      credential.helper = "cache";
      alias = {
        lg = "lg4";
        lg1 = "lg1-specific --all";
        lg2 = "lg2-specific --all";
        lg3 = "lg3-specific --all";
        lg4 = "log --graph --oneline --decorate --all";
        grhh = "reset --hard";
        nuke = "!git reset --hard && git clean -fdx";
        history = "!git log --color=always --oneline | fzf --reverse --multi --ansi --preview 'git show --color=always {+1}'";
        rank = "!git shortlog -n -s --no-merges | nl | grep --color -z -E 'Ivan Ribeiro|IVSOP'";
        review = "!git diff --name-only | fzf -m --ansi --preview 'git diff --color=always -- {-1}'";
        lg1-specific = "log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(auto)%d%C(reset)'";
        lg2-specific = "log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold cyan)%aD%C(reset) %C(bold green)(%ar)%C(reset)%C(auto)%d%C(reset)%n''          %C(white)%s%C(reset) %C(dim white)- %an%C(reset)'";
        lg3-specific = "log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold cyan)%aD%C(reset) %C(bold green)(%ar)%C(reset) %C(bold cyan)(committed: %cD)%C(reset) %C(auto)%d%C(reset)%n''          %C(white)%s%C(reset)%n''          %C(dim white)- %an <%ae> %C(reset) %C(dim white)(committer: %cn <%ce>)%C(reset)'";
      };
    };
  };

  # NixOS 27.05 links /bin to /usr/bin, so this covers both #!/bin/bash
  # and #!/usr/bin/bash. Prefer `#!/usr/bin/env bash` in new scripts.
  systemd.tmpfiles.rules = [
    "L+ /usr/bin/bash - - - - ${pkgs.bashInteractive}/bin/bash"
  ];
}
