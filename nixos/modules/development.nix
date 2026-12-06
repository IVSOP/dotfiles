# One development environment for the desktop, laptop, and regular server.
{ pkgs, ... }:

let
  pins = import ../pins.nix;
  mingw = pkgs.pkgsCross.mingw-msvcrt-x86_64;

  # Keep the profiler compatible with 0.13.1 clients, even after nixpkgs updates.
  # Use native Wayland under Hyprland and GTK for open/save dialogs.
  tracy = assert pkgs.${pins.tracy.attribute}.version == pins.tracy.version;
    pkgs.${pins.tracy.attribute}.override {
      withWayland = true;
      withGtkFileSelector = true;
    };
in
{
  imports = [ ./rust-native.nix ./solana.nix ];

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  # ── Foreign binaries (nix-ld) ─────────────────────────────────────────
  # Lets prebuilt, non-Nix binaries run: the Android NDK toolchain that
  # Android Studio's SDK Manager downloads into ~/Android/Sdk, pip wheels, etc.
  programs.nix-ld.enable = true;

  # ── Rust ──────────────────────────────────────────────────────────────
  environment.etc."rustup/settings.toml".text = ''
    default_toolchain = "stable"
  '';

  # Linker + libpthread search path for the x86_64-pc-windows-gnu target.
  environment.variables.CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER =
    "${mingw.stdenv.cc}/bin/x86_64-w64-mingw32-gcc";
  environment.variables.CARGO_TARGET_X86_64_PC_WINDOWS_GNU_RUSTFLAGS =
    "-L ${mingw.windows.pthreads}/lib";
  # cargo-examples / wasm-server-runner are not in nixpkgs; `cargo install` them.
  environment.sessionVariables.PATH = [ "$HOME/.cargo/bin" ];

  # ── Android ───────────────────────────────────────────────────────────
  # SDK and NDK are managed by Android Studio's SDK Manager, not by Nix,
  # so they live in a writable dir Studio can update. nix-ld (above) is what
  # makes the NDK's prebuilt clang runnable outside Studio's FHS sandbox.
  environment.sessionVariables.ANDROID_HOME = "$HOME/Android/Sdk";

  # Blank Swing windows under Hyprland. This is all android-studio's
  # `tiling_wm = true` override did, minus the rebuild.
  environment.sessionVariables._JAVA_AWT_WM_NONREPARENTING = "1";
  # cargo-ndk needs a concrete version dir; set once the NDK is installed:
  # environment.sessionVariables.ANDROID_NDK_HOME = "$HOME/Android/Sdk/ndk/<version>";

  environment.systemPackages = with pkgs; [
    # ─ Dev tools ─
    gcc
    go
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
    cargo-ndk                      # wires the NDK linker for android targets
    mingw.stdenv.cc                 # x86_64-w64-mingw32-gcc, linker for windows-gnu
    nodejs
    yarn                           # anchor test runner shells out to yarn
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
