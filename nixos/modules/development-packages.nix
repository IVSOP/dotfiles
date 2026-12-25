{ lib, pkgs, ... }:

let
  pins = import ../pins.nix;
  agave = (lib.importJSON ../sources.json).agave;

  solana = pkgs.stdenvNoCC.mkDerivation {
    pname = "solana-cli";
    inherit (agave) version;
    src = pkgs.fetchurl {
      url = "https://github.com/anza-xyz/agave/releases/download/v${agave.version}/solana-release-x86_64-unknown-linux-gnu.tar.bz2";
      inherit (agave) hash;
    };
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = with pkgs; [
      stdenv.cc.cc.lib
      systemdLibs
      openssl
    ];
    dontStrip = true;
    installPhase = ''
      mkdir -p "$out/bin"
      install -m755 bin/{solana,solana-*,spl-token,agave-ledger-tool,cargo-*-sbf} "$out/bin/"
    '';
  };

  nativeLibraries = with pkgs; [
    alsa-lib
    systemdLibs
    openssl
    libxkbcommon
    wayland
    vulkan-loader
    libGL
    libGLU
    libx11
    libxcursor
    libxi
    libxrandr
  ];

  # Keep the profiler compatible with 0.13.1 clients, even after nixpkgs updates.
  # Use native Wayland under Hyprland and GTK for open/save dialogs.
  tracy =
    assert pkgs.${pins.tracy.attribute}.version == pins.tracy.version;
    pkgs.${pins.tracy.attribute}.override {
      withWayland = true;
      withGtkFileSelector = true;
    };
in
{
  environment.etc."rustup/settings.toml".text = ''
    default_toolchain = "stable"
  '';
  environment.sessionVariables.PATH = [ "$HOME/.cargo/bin" ];

  environment.variables.PKG_CONFIG_PATH = lib.concatStringsSep ":" [
    (lib.makeSearchPathOutput "dev" "lib/pkgconfig" nativeLibraries)
    "${pkgs.xorgproto}/share/pkgconfig"
  ];

  # Winit loads display backends at runtime.
  programs.zsh.interactiveShellInit = ''
    export LD_LIBRARY_PATH="''${LD_LIBRARY_PATH:+$LD_LIBRARY_PATH:}${lib.makeLibraryPath nativeLibraries}"
  '';

  environment.systemPackages = with pkgs; [
    # ─ Dev tools ─
    gcc
    go
    gopls
    delve
    gnumake
    cmake
    meson
    ninja
    pkg-config
    cpio
    rustup
    solana
    nodejs
    yarn
    maven
    (python3.withPackages (ps: [ ps.pyyaml ])) # YAML inventory parsing in deployment scripts
    postgresql
    typst
    fastfetch
    gdb
    valgrind
    tracy
    glew
    renderdoc

    # ─ Databases ─
    mongodb-ce
    mongosh

    # ─ Android ─
    # NB: no .override here. android-studio isn't on cache.nixos.org (unfree),
    # so any override forks the derivation into a 4 GB local rebuild fed by a
    # 1.3 GB source fetch. tiling_wm only sets _JAVA_AWT_WM_NONREPARENTING,
    # which the shared sessionVariables set above.
    android-studio
    android-tools # adb/fastboot; programs.adb was removed (systemd 258 uaccess)
  ];
}
