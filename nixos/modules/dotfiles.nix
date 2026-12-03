# Declarative ~/.config and ~ symlinks into the dotfiles repo.
#
# `L+` recreates the link on every rebuild and on boot, deleting whatever is
# at the path first — so only list paths whose real content lives in
# ~/dotfiles. If an app ever replaces one of these with a real file, the next
# rebuild silently throws that file away.
#
# Symlinks (not copies) on purpose: editing ~/.config/hypr/hyprland.conf edits
# the repo, no rebuild needed. Nix only owns the wiring, not the contents.
{ inputs, lib, pkgs, ... }:
let
  user = "ivsopi3";
  home = "/home/${user}";
  dots = "${home}/dotfiles";
  ianaConfig = "${home}/.config/herdr-app/themes/iana.json";
  ianaDotfile = "${dots}/herdr-app/themes/iana.json";
  ianaEtc = "/etc/herdr-app/themes/iana.json";
  ianaSource = "${inputs.herdr-mods}/iana-herdr/themes/iana.json";

  # .zshrc sources this path and expects fzf-tab under custom/plugins.
  ohMyZsh = pkgs.runCommand "oh-my-zsh-with-fzf-tab" { } ''
    cp -rs ${pkgs.oh-my-zsh}/share/oh-my-zsh $out
    chmod u+w $out $out/custom $out/custom/plugins
    ln -s ${pkgs.zsh-fzf-tab}/share/fzf-tab $out/custom/plugins/fzf-tab
  '';

  link = target: source: "L+ ${target} - ${user} users - ${source}";
  dir = target: mode: "d ${target} ${mode} ${user} users - -";

  # ~/.config/<n> -> ~/dotfiles/<n>
  configLinks = [
    "alacritty"
    "dunst"
    "electron-flags.conf"
    "flameshot"
    "fontconfig"
    "gtk-2.0"
    "gtk-3.0"
    "gtk-4.0"
    "hypr"
    "mimeapps.list"
    "nemo"
    "nvim"
    "obs-studio"
    "rofi"
    "sway"
    "tmux"
    "waybar"
    "wireplumber"
  ];

  # Only create these links when the app has no file at the path yet.
  configLinksIfMissing = [
    "Code/User/settings.json"
    "herdr-app/settings.json"
    "herdr-app/keys.json"
    "herdr-app/layouts/Custom.json"
    "herdr-app/layouts/Custom.svg"
    "herdr-app/layouts/.state/Custom.json"
  ];

  # ~/<n> -> ~/dotfiles/home_dotfiles/<n>
  homeLinks = [
    ".bash_aliases"
    ".bash_funcs"
    ".bash_logout"
    ".bashrc"
    ".nanorc"
    ".nvidia-settings-rc"
    ".profile"
    ".xsessionrc"
    ".zprofile"
    ".zshenv"
    ".zshrc"
  ];

  # Files that live *inside* a directory full of machine-local state, so the
  # directory itself must stay real and only the one config file is linked.
  # Linking ~/.ssh wholesale would take the private keys with it.
  #
  # ~/.codex/config.toml deliberately isn't here: codex rewrites it itself
  # (trust levels, dismissed notices, nux counters), so a link just turns
  # every codex run into a dirty git tree. Settings we actually care about go
  # through Codex's own configuration.
  nestedLinks = [
    ".ssh/config"
  ];

  # Anything that doesn't follow the patterns above.
  extraLinks = {
    "${home}/.config/hyprmoncfg" = "${dots}/hypr/monitor-profiles";
    "${home}/.local/share/applications/nemo-mpv-image.desktop" = "${dots}/nemo/nemo-mpv-image.desktop";
  };
in
{
  # Stable target follows rebuilds while the home link preserves manual installs.
  environment.etc."oh-my-zsh".source = ohMyZsh;
  environment.etc."herdr-app/themes/iana.json".source = ianaSource;

  # Migrate the managed symlink while preserving manually installed themes.
  system.activationScripts.herdrIanaTheme = {
    deps = [ "etc" "users" ];
    text = ''
      if [ "$(${pkgs.coreutils}/bin/readlink -- ${ianaConfig})" = ${ianaDotfile} ]; then
        ${lib.getExe' pkgs.util-linux.bin "runuser"} -u ${user} -- \
          ${pkgs.coreutils}/bin/ln -sfnT -- ${ianaEtc} ${ianaConfig}
      fi
    '';
  };

  systemd.tmpfiles.rules =
    # Explicit parents prevent tmpfiles from creating root-owned home directories.
    [
      (dir "${home}/.cache" "0700")
      (dir "${home}/.config" "0755")
      (dir "${home}/.config/Code" "0700")
      (dir "${home}/.config/Code/User" "0755")
      (dir "${home}/.config/herdr-app" "0700")
      (dir "${home}/.config/herdr-app/layouts" "0755")
      (dir "${home}/.config/herdr-app/layouts/.state" "0755")
      (dir "${home}/.config/herdr-app/themes" "0755")
      (dir "${home}/.ssh" "0700")
      (dir "${home}/.local" "0755")
      (dir "${home}/.local/share" "0755")
      (dir "${home}/.local/share/applications" "0755")
      # L (without +) preserves manually installed files.
      "L ${home}/.oh-my-zsh - ${user} users - /etc/oh-my-zsh"
      "L ${ianaConfig} - ${user} users - ${ianaEtc}"
    ]
    ++ map (n: link "${home}/.config/${n}" "${dots}/${n}") configLinks
    ++ map (n: "L ${home}/.config/${n} - ${user} users - ${dots}/${n}") configLinksIfMissing
    ++ map (n: link "${home}/${n}" "${dots}/home_dotfiles/${n}") (homeLinks ++ nestedLinks)
    ++ builtins.attrValues (builtins.mapAttrs link extraLinks);
}
