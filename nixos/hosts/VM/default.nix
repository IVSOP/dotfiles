{
  inputs,
  lib,
  modulesPath,
  pkgs,
  vmDotfiles,
  ...
}:
let
  platformTools = import ../../modules/solana-platform-tools.nix { inherit pkgs; };
in
{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ../../modules/codex.nix
    ../../modules/desktop-apps.nix
    ../../modules/development-packages.nix
    ../../modules/oh-my-zsh.nix
    ../../profiles/workstation/hyprland.nix
  ];

  _module.args.vmDotfiles = lib.mkDefault null;

  networking.hostName = "VM";
  networking.useDHCP = true;
  services.openssh.enable = false;
  system.stateVersion = "26.05";
  time.timeZone = "Europe/Lisbon";

  # QCOW2 allocates host storage on demand up to this guest disk capacity.
  virtualisation.diskSize = 128 * 1024;
  boot.loader.grub.enable = false;
  fileSystems = {
    "/" = {
      device = "/dev/disk/by-label/nixos";
      fsType = "ext4";
      autoResize = true;
    };
    "/nix/store" = {
      device = "nix-store";
      fsType = "virtiofs";
      neededForBoot = true;
      options = [
        "ro"
        "nodev"
        "nosuid"
      ];
    };
  };

  users.users.ivm = {
    isNormalUser = true;
    shell = pkgs.zsh;
    extraGroups = [ "docker" ];
  };

  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
  };

  programs.zsh.enable = true;
  programs.git.enable = true;
  programs.nix-ld.enable = true;
  programs.steam = {
    enable = true;
    extest.enable = true;
  };
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nixpkgs.config.allowUnfree = true;

  services.displayManager = {
    ly.enable = true;
    defaultSession = "hyprland";
    autoLogin = {
      enable = true;
      user = "ivm";
    };
  };
  services.getty.autologinUser = "ivm";

  systemd.services.ivm-solana-platform-tools = {
    description = "Link the packaged Solana SBF toolchain for ivm";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-tmpfiles-setup.service" ];
    before = [
      "display-manager.service"
      "getty@tty1.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      User = "ivm";
    };
    script = ''
      cache_dir=/home/ivm/.cache/solana/${platformTools.version}
      tools="$cache_dir/platform-tools"
      mkdir -p "$cache_dir"
      if [ -e "$tools" ] && [ ! -L "$tools" ]; then
        backup_dir=$(mktemp -d "$cache_dir/platform-tools.backup.XXXXXX")
        mv -T -- "$tools" "$backup_dir/platform-tools"
      fi
      ln -sfnT -- ${platformTools} "$tools"
    '';
  };

  systemd.services.ivm-dotfiles = lib.mkIf (vmDotfiles != null) {
    description = "Create the ivm dotfiles checkout";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-tmpfiles-setup.service" ];
    before = [
      "display-manager.service"
      "getty@tty1.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      User = "ivm";
      WorkingDirectory = "/home/ivm";
    };
    script = ''
      if [ ! -e dotfiles ]; then
        ${lib.getExe pkgs.git} -c safe.directory=${vmDotfiles.repo} clone --no-local --branch main ${vmDotfiles.repo} dotfiles
        ${lib.getExe pkgs.git} -C dotfiles remote set-url origin ${vmDotfiles.url}
      fi
      # Migrate the empty .zshrc from older images while preserving edits.
      if [ -f .zshrc ] && [ ! -L .zshrc ] && [ ! -s .zshrc ]; then
        ln -sfnT dotfiles/home_dotfiles/.zshrc .zshrc
      fi
    '';
  };

  systemd.tmpfiles.rules =
    let
      home = "/home/ivm";
      link = target: source: "L ${home}/${target} - ivm users - ${source}";
    in
    [
      "d ${home}/.config 0755 ivm users - -"
      (link ".oh-my-zsh" "/etc/oh-my-zsh")
    ]
    ++ map (name: link ".config/${name}" "${home}/dotfiles/${name}") [
      "dunst"
      "hypr"
      "rofi"
      "waybar"
    ]
    ++ map (name: link name "${home}/dotfiles/home_dotfiles/${name}") [
      ".bash_aliases"
      ".bash_funcs"
      ".zshenv"
      ".zshrc"
    ];

  # Keep Waybar's output watcher active without applying physical monitor profiles.
  systemd.user.tmpfiles.users.ivm.rules = [
    "d %t/hypr-monitor-ui 0700 - - - -"
    "f %t/hypr-monitor-ui/paused 0600 - - - -"
  ];

  environment.etc."hypr/vm.lua".source = ./hyprland.lua;
  environment.sessionVariables = {
    HYPRLAND_CONFIG = "/etc/hypr/vm.lua";
    XCURSOR_THEME = "Adwaita";
  };

  fonts.packages = with pkgs; [
    cantarell-fonts
    nerd-fonts.jetbrains-mono
    nerd-fonts.symbols-only
  ];

  environment.variables.EDITOR = "nvim";
  environment.systemPackages = with pkgs; [
    # Prefer the offline toolchain over rustup's shims.
    (lib.hiPrio rustc)
    (lib.hiPrio cargo)

    # Shell and development
    neovim
    tmux
    zellij
    delta
    git-lfs
    lazygit
    lazydocker
    herdr-core
    inputs.herdr-mods.packages.${pkgs.stdenv.hostPlatform.system}.crit-iana
    herdr-desktop
    claude-code
    codex
    unityhub
    dbeaver-bin
    eza
    bat
    fzf
    ripgrep
    fd
    jq
    gum
    chafa
    yazi
    fend
    tldr
    man-pages
    nixfmt-tree
    gnupg
    age
    openssl
    apacheHttpd

    # Files, networking and monitoring
    wget
    curl
    yt-dlp
    unzip
    zip
    file
    tree
    pv
    zstd
    rsync
    sshfs
    (callPackage ../../modules/localsend-cli.nix { })
    restic
    backrest
    inputs.backup-parser.packages.${pkgs.stdenv.hostPlatform.system}.default
    immich-cli
    dnsutils
    doggo
    somo
    nethogs
    netcat-openbsd
    w3m
    tailscale
    cloudflare-warp
    psmisc
    stress
    gdu
    duf
    htop
    btop
    usbutils
    pciutils

    # Hyprland session and utilities
    alacritty
    dunst
    rofi
    waybar
    hyprpaper
    hypridle
    hyprlock
    hyprsunset
    hyprpicker
    hyprmoncfg
    networkmanagerapplet
    solaar
    nemo-with-extensions
    glib.bin
    android-file-transfer
    file-roller
    pavucontrol
    desktop-file-utils
    adwaita-icon-theme
    wl-clipboard
    wl-clip-persist
    brightnessctl
    playerctl
    libnotify
    slurp
    grim
    hyprshot
    satty
    swaybg
    wayland-utils
    wlprop
    libsForQt5.qtwayland
    kdePackages.qtwayland
    wdisplays

    # Hyprland plugin build dependencies
    hyprland.dev
    pixman
    libdrm
    pango
    libinput
    wayland
    libxkbcommon

    # Applications and media
    google-chrome
    telegram-desktop
    discord
    obsidian
    pinta
    inkscape
    kdePackages.kdenlive
    libresprite
    libreoffice
    blender
    qbittorrent
    pandoc
    veracrypt
    ffmpeg-full
    libavif
    mpv
    ffmpegthumbnailer
    mediainfo
    imagemagick
    qpwgraph
    wineWow64Packages.stable
    protontricks
  ];
}
