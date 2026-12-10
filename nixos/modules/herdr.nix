{ inputs, pkgs, ... }:

let
  source = inputs.herdr-mods;
  packages = source.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [ source.nixosModules.herdr-mods ];

  environment.systemPackages = [ packages.crit-iana ];

  fonts.packages = with pkgs; [
    geist-font
    jetbrains-mono
  ];

  programs.herdr-desktop = {
    modUser = "ivsopi3";
    mods = {
      inherit (packages)
        agents-space-names
        better-file-preview
        better-files
        crit
        custom-tabs
        focus-to-hover
        herdr-folders
        markdown-notes
        mods-manager
        personal-workspace-chrome
        session-bar
        tabbed-changes
        ;
    };
  };
}
