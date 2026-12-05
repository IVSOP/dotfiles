{ lib, modulesPath, pkgs, vmDotfiles, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ../../profiles/workstation/hyprland.nix
  ];

  _module.args.vmDotfiles = lib.mkDefault null;
  image.modules.qemu-efi.assertions = [
    {
      assertion = vmDotfiles != null;
      message = "Build the VM image with ./vm/build-vm.sh to fetch the latest dotfiles.";
    }
  ];

  networking.hostName = "VM";
  networking.useDHCP = true;
  services.openssh.enable = false;
  system.stateVersion = "26.05";
  time.timeZone = "Europe/Lisbon";

  # QCOW2 allocates blocks on demand. The guest sees at most 16 GiB.
  virtualisation.diskSize = 16 * 1024;

  users.users.ivm = {
    isNormalUser = true;
    shell = pkgs.zsh;
  };

  programs.zsh.enable = true;
  programs.git.enable = true;
  programs.nix-ld.enable = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  services.displayManager = {
    ly.enable = true;
    defaultSession = "hyprland";
    autoLogin = {
      enable = true;
      user = "ivm";
    };
  };
  services.getty.autologinUser = "ivm";

  systemd.services.ivm-dotfiles = lib.mkIf (vmDotfiles != null) {
    description = "Create the ivm dotfiles checkout";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-tmpfiles-setup.service" ];
    before = [ "display-manager.service" "getty@tty1.service" ];
    unitConfig.ConditionPathExists = "!/home/ivm/dotfiles";
    serviceConfig = {
      Type = "oneshot";
      User = "ivm";
      WorkingDirectory = "/home/ivm";
      ExecStart = [
        "${pkgs.git}/bin/git -c safe.directory=${vmDotfiles.repo} clone --no-local --branch main ${vmDotfiles.repo} dotfiles"
        "${pkgs.git}/bin/git -C dotfiles remote set-url origin ${vmDotfiles.url}"
      ];
    };
  };

  systemd.tmpfiles.rules = [
    # An empty user file skips Zsh's first-run wizard and keeps the global config.
    "f /home/ivm/.zshrc 0644 ivm users - -"
    "d /home/ivm/.config 0755 ivm users -"
    "L /home/ivm/.config/hypr - ivm users - /home/ivm/dotfiles/hypr"
    "L /home/ivm/.config/rofi - ivm users - /home/ivm/dotfiles/rofi"
  ];

  environment.variables.EDITOR = "nvim";
  environment.systemPackages = with pkgs; [
    alacritty
    rofi
    nemo
    neovim
    tmux
    ripgrep
    fd
    eza
    bat
    jq
    unzip
    file
    gcc
    gnumake
    cmake
    ninja
    pkg-config
    gdb
    python3
    nodejs
    go
    rustc
    cargo
  ];
}
