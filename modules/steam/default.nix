# Steam, with a launcher that opens Big Picture for controller-only use.
{ pkgs, ... }:
{
  programs.steam = {
    enable = true;
    # NVIDIA's XWayland drops the alpha of CEF's GPU-composited windows,
    # so toasts and popups get black boxes. Turning off GPU rendering in
    # Steam's settings instead is too slow at 4K.
    package = pkgs.steam.override { extraArgs = "-cef-disable-gpu-compositing"; };
  };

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
