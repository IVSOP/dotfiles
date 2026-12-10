{
  lib,
  modulesPath,
  pkgs,
  vmDotfiles,
  vmPlatformTools,
  ...
}:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ../../modules/oh-my-zsh.nix
    ../../modules/rust-native.nix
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
      cache_dir=/home/ivm/.cache/solana/${vmPlatformTools.version}
      tools="$cache_dir/platform-tools"
      mkdir -p "$cache_dir"
      if [ -e "$tools" ] && [ ! -L "$tools" ]; then
        backup_dir=$(mktemp -d "$cache_dir/platform-tools.backup.XXXXXX")
        mv -T -- "$tools" "$backup_dir/platform-tools"
      fi
      ln -sfnT -- ${vmPlatformTools} "$tools"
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
  # Keep the VM's offline Rust toolchain alongside the desktop's rustup.
  environment.systemPackages = [
    (lib.hiPrio pkgs.rustc)
    (lib.hiPrio pkgs.cargo)
  ];
}
