{ pkgs, ... }:

{
  # The dotfiles' .zshrc expects fzf-tab under custom/plugins.
  environment.etc."oh-my-zsh".source = pkgs.runCommand "oh-my-zsh-with-fzf-tab" { } ''
    cp -rs ${pkgs.oh-my-zsh}/share/oh-my-zsh $out
    chmod u+w $out $out/custom $out/custom/plugins
    ln -s ${pkgs.zsh-fzf-tab}/share/fzf-tab $out/custom/plugins/fzf-tab
  '';
}
