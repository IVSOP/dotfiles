{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ./session.nix
    ./services.nix
    ../../modules/desktop-apps.nix
    ../../modules/obsidian.nix
    inputs.steam-controller-status.nixosModules.default
  ];

  programs.git.config.core.editor = "code --wait";

  # OBS Virtual Camera uses the v4l2loopback module.
  boot.extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];

  # ── System packages ──────────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    # ─ Hyprland ecosystem ─
    hyprpaper
    hypridle
    hyprlock
    hyprsunset
    hyprpicker
    hyprmoncfg

    # ─ Desktop ─
    dunst
    rofi
    networkmanagerapplet
    nemo-with-extensions
    glib.bin # gio command-line tools
    android-file-transfer # aft-mtp-mount / aft-mtp-cli
    file-roller
    pavucontrol
    desktop-file-utils
    waybar
    google-chrome

    # ─ Terminals ─
    alacritty

    # ─ Wayland clipboard / utils ─
    wl-clipboard
    wl-clip-persist
    brightnessctl
    playerctl
    libnotify
    slurp
    grim
    hyprshot
    satty
    swaybg # sway/scripts/set-bg.sh
    wayland-utils
    wlprop
    libsForQt5.qtwayland
    kdePackages.qtwayland

    # ─ Media ─
    ffmpeg-full
    libavif # avifenc, the encoder sway/scripts/screenshot*.sh pipe into
    mpv
    ffmpegthumbnailer # Nemo previews for MP4, MKV, WebM, etc.
    mediainfo
    imagemagick
    qpwgraph

    # ─ Development ─
    herdr-desktop
    unityhub

    # ─ Hyprland plugin build deps ─
    hyprland.dev
    pixman
    libdrm
    pango
    libinput
    wayland
    libxkbcommon

    # ─ Apps ─
    dbeaver-bin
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

    # ─ Gaming ─
    heroic
    mangohud
    wineWow64Packages.stable
    protontricks

    # ─ Virtualisation ─
    virt-viewer
    swtpm

    # ─ Backup / Sync ─
    restic
    backrest

    # ─ Network tools ─
    dnsutils # dig, nslookup, host, nsupdate
    doggo # Modern DNS client with DoH and DoT support
    somo
    cloudflare-warp
    tailscale

    # ─ System monitoring ─
    htop
    btop
    amdgpu_top

    # Docker prefers pass, so expose only the Secret Service helper.
    (runCommand "docker-credential-secretservice" { } ''
      mkdir -p "$out/bin"
      ln -s ${docker-credential-helpers}/bin/docker-credential-secretservice "$out/bin/"
    '')
    seahorse

    # ─ Encryption / Security ─
    veracrypt

    # ─ Misc ─
    adwaita-icon-theme
    solaar
    wdisplays
    sbctl
  ];

  # ── Steam ────────────────────────────────────────────────────────────
  programs.steam = {
    enable = true;
    extest.enable = true;
  };

  # The Hyprland startup hook starts the applet alongside Solaar.
  programs.steam-controller-status = {
    enable = true;
    autostart = false;
  };

  # ── Nemo defaults ────────────────────────────────────────────────────
  # Nemo reads org.cinnamon.desktop.default-applications.terminal, whose
  # schema default is gnome-terminal (not installed) — so the menu item
  # silently did nothing.
  programs.dconf = {
    enable = true;
    profiles.user.databases = [
      {
        settings."org/cinnamon/desktop/applications/terminal".exec = "alacritty";
        settings."org/nemo/preferences" = {
          show-hidden-files = true;
          show-image-thumbnails = "local-only";
          # Nemo shares this limit across images and videos; allow up to 10 GiB.
          thumbnail-limit = lib.gvariant.mkUint64 (10 * 1024 * 1024 * 1024);
        };
      }
    ];
  };
}
