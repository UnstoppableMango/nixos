# Steam, with a launcher that opens Big Picture for controller-only use.
{ pkgs, ... }:
{
  programs.steam.enable = true;

  nixpkgs.config.allowUnfreePackages = [
    "steam"
    "steam-unwrapped"
  ];

  environment.systemPackages = [
    (pkgs.makeDesktopItem {
      name = "steam-bigpicture";
      desktopName = "Steam Big Picture";
      icon = "steam";
      # Also switches a Steam that is already running in desktop mode.
      exec = "steam steam://open/bigpicture";
      categories = [ "Game" ];
    })
  ];
}
