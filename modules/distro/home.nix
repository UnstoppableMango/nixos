# The half of the distro for each account in `home-manager.users`, read from the machine's `distro` options.
{ inputs }:
{
  config,
  osConfig,
  lib,
  ...
}:
let
  cfg = osConfig.distro;
in
{
  imports = with inputs; [
    plasma-manager.homeModules.plasma-manager
    dotfiles.homeModules.dotfiles
    # Options dotfiles' modules set even when they are off.
    nixvim.homeModules.nixvim
    sops-nix.homeManagerModules.sops
    dotfiles.inputs.stylix.homeModules.stylix
    dotfiles.inputs.direnv-instant.homeModules.direnv-instant
  ];

  programs.plasma = lib.mkIf cfg.plasma.enable {
    enable = true;
    # Powerlevel10k's glyphs need its Nerd Font, which Konsole takes from here.
    fonts.fixedWidth = lib.mkIf cfg.shell.enable {
      family = config.dotfiles.zsh.font;
      pointSize = 10;
    };
    workspace = lib.mkIf cfg.theme.enable {
      colorScheme = "Sweet";
      iconTheme = "candy-icons";
      cursor.theme = "Sweet-cursors";
      widgetStyle = "kvantum";
      windowDecorations = {
        library = "org.kde.kwin.aurorae";
        theme = "__aurorae__svg__Sweet-Dark";
      };
    };
  };

  xdg.configFile."Kvantum/kvantum.kvconfig" = lib.mkIf cfg.theme.enable {
    text = ''
      [General]
      theme=Sweet
    '';
  };

  dotfiles.zsh.enable = lib.mkDefault cfg.shell.enable;
  dotfiles.fonts.enable = lib.mkDefault cfg.shell.enable;
  dotfiles.zen.enable = lib.mkDefault cfg.browsers.enable;

  home.stateVersion = lib.mkDefault osConfig.system.stateVersion;
}
