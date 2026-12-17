{ pkgs, ... }:

let
  pins = import ../pins.nix;
  mingw = pkgs.pkgsCross.mingw-msvcrt-x86_64;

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
  imports = [
    ./rust-native.nix
    ./solana.nix
  ];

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
    cargo-edit
    cargo-expand
    wasm-bindgen-cli
    wasm-pack
    cargo-ndk # wires the NDK linker for android targets
    mingw.stdenv.cc # x86_64-w64-mingw32-gcc, linker for windows-gnu
    nodejs
    yarn # anchor test runner shells out to yarn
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
