{ inputs, pkgs, ... }:

let
  inherit (import ./overlays.nix inputs) hy3Overlay;
in
{
  imports = [ "${inputs.rofi-themer}/nixos-module.nix" ];

  nixpkgs.overlays = [ hy3Overlay ];
  hardware.graphics.enable = true;
  programs.hyprland.enable = true;
  services.rofi-themer.enable = true;
  environment.etc."hypr/libhy3.so".source = "${pkgs.hy3}/lib/libhy3.so";

  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  };
}
