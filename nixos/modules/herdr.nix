{ inputs, pkgs, ... }:

let
  source = inputs.herdr-mods;
  mods = source.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [ source.nixosModules.herdr-mods ];

  programs.herdr-desktop = {
    modUser = "ivsopi3";
    mods = {
      inherit (mods)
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
        tabbed-changes;
    };
  };
}
