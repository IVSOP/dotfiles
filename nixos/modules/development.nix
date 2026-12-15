# One development environment for the desktop, laptop, and regular server.
{ pkgs, ... }:

let
  mingw = pkgs.pkgsCross.mingw-msvcrt-x86_64;
  platformTools = import ./solana-platform-tools.nix { inherit pkgs; };
in
{
  imports = [ ./development-packages.nix ];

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
  environment.variables.CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER = "${mingw.stdenv.cc}/bin/x86_64-w64-mingw32-gcc";
  environment.variables.CARGO_TARGET_X86_64_PC_WINDOWS_GNU_RUSTFLAGS = "-L ${mingw.windows.pthreads}/lib";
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

  # Where cargo-build-sbf looks for platform-tools. Interpolating the store
  # path also GC-roots it. Explicit parents keep the cache writable by the user.
  systemd.tmpfiles.rules = [
    "d /home/ivsopi3/.cache/solana 0755 ivsopi3 users - -"
    "d /home/ivsopi3/.cache/solana/${platformTools.version} 0755 ivsopi3 users - -"
    "L+ /home/ivsopi3/.cache/solana/${platformTools.version}/platform-tools - ivsopi3 users - ${platformTools}"
  ];
}
