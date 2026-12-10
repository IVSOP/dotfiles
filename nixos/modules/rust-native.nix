{ lib, pkgs, ... }:

let
  rustNativeDeps = with pkgs; [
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
in
{
  environment.variables.PKG_CONFIG_PATH =
    lib.makeSearchPathOutput "dev" "lib/pkgconfig"
      rustNativeDeps;

  # Winit and other Rust crates load these libraries at runtime. Keep the
  # search path in interactive shells to avoid affecting system services.
  programs.zsh.interactiveShellInit = ''
    export LD_LIBRARY_PATH="${lib.makeLibraryPath rustNativeDeps}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
  '';
}
