# Helix text editor
{ dotfiles, pkgs, ... }:
{
  home.packages = [ pkgs.helix ];
  xdg.configFile."helix/languages.toml".source = dotfiles + "/configs/helix/languages.toml";
  xdg.configFile."helix/config.toml".source = dotfiles + "/configs/helix/config.toml";

  # config.toml sets `shell = ["hx-shell"]`: it runs ordinary commands through
  # `zsh -c` and hands `g x` its editor data as arguments, not shell text. `g x`
  # then runs obsidian-open-link to open the Obsidian link under the cursor.
  home.file.".local/bin/hx-shell" = {
    source = dotfiles + "/bin/hx-shell";
    executable = true;
  };
  home.file.".local/bin/obsidian-open-link" = {
    source = pkgs.writeShellScript "obsidian-open-link" ''
      exec ${pkgs.python313}/bin/python3 ${dotfiles + "/bin/obsidian-open-link"} "$@"
    '';
    executable = true;
  };
}
