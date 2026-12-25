# One development environment for the desktop, laptop, and regular server.
{
  imports = [ ./development-packages.nix ];

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  # ── Foreign binaries (nix-ld) ─────────────────────────────────────────
  # Lets prebuilt, non-Nix binaries run: the Android NDK toolchain that
  # Android Studio's SDK Manager downloads into ~/Android/Sdk, pip wheels, etc.
  programs.nix-ld.enable = true;

  # ── Android ───────────────────────────────────────────────────────────
  # SDK and NDK are managed by Android Studio's SDK Manager, not by Nix,
  # so they live in a writable dir Studio can update. nix-ld (above) is what
  # makes the NDK's prebuilt clang runnable outside Studio's FHS sandbox.
  environment.sessionVariables.ANDROID_HOME = "$HOME/Android/Sdk";

  # Blank Swing windows under Hyprland. This is all android-studio's
  # `tiling_wm = true` override did, minus the rebuild.
  environment.sessionVariables._JAVA_AWT_WM_NONREPARENTING = "1";
}
