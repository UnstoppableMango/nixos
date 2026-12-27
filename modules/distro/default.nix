# A desktop for a machine outside this clan, which imports it from its own flake.
{ inputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.distro;
  part = description: lib.mkEnableOption description // { default = true; };
in
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.self.nixosModules.gaming-vm
    ../gc
    ../nix
  ];

  options.distro = {
    plasma.enable = part "KDE Plasma";
    theme.enable = part "the Sweet look";
    shell.enable = part "zsh with Powerlevel10k";
    browsers.enable = part "Firefox and Zen Browser";
    apps.enable = part "Flathub apps through Discover";
    gaming.enable = part "Steam, gamemode, MangoHud and ProtonUp-Qt";
  };

  config = lib.mkMerge [
    {
      home-manager = {
        # dotfiles' modules add overlays, which Home Manager refuses on the system's pkgs.
        useGlobalPkgs = false;
        useUserPackages = true;
        sharedModules = [ (import ./home.nix { inherit inputs; }) ];
      };
      # ../nix leaves these to clan-core, which this machine does not have.
      nix.settings.experimental-features = [
        "nix-command"
        "flakes"
      ];
      networking.networkmanager.enable = true;
      hardware.bluetooth.enable = true;
    }
    (lib.mkIf cfg.plasma.enable {
      services.desktopManager.plasma6.enable = true;
      services.displayManager.sddm = {
        enable = true;
        wayland.enable = true;
      };
    })
    (lib.mkIf cfg.theme.enable {
      environment.systemPackages = with pkgs; [
        sweet-nova
        candy-icons
        kdePackages.qtstyleplugin-kvantum
      ];
    })
    (lib.mkIf cfg.shell.enable {
      programs.zsh.enable = true;
      users.defaultUserShell = pkgs.zsh;
    })
    (lib.mkIf cfg.browsers.enable { programs.firefox.enable = true; })
    (lib.mkIf cfg.apps.enable {
      services.flatpak.enable = true;
      # NixOS has no option for remotes.
      systemd.services.flathub = {
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        serviceConfig = {
          Type = "oneshot";
          Restart = "on-failure";
          RestartSec = 10;
        };
        script = "${lib.getExe pkgs.flatpak} remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo";
      };
    })
    (lib.mkIf cfg.gaming.enable {
      programs.steam.enable = true;
      programs.gamemode.enable = true;
      environment.systemPackages = with pkgs; [
        mangohud
        protonup-qt
      ];
      nixpkgs.config.allowUnfreePackages = [
        "steam"
        "steam-unwrapped"
      ];
    })
  ];
}
