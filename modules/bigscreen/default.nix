# Plasma Bigscreen, Plasma's TV shell, logged in automatically on the attached
# display. The normal Plasma session stays in SDDM for manual logins.
# nixpkgs packages Bigscreen but has no option for it (NixOS/nixpkgs#577476).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.bigscreen;
in
{
  options.bigscreen = {
    enable = lib.mkEnableOption "Plasma Bigscreen, logged in automatically on the attached display";

    package = lib.mkPackageOption pkgs [ "kdePackages" "plasma-bigscreen" ] { };

    user = lib.mkOption {
      type = lib.types.str;
      default = "tv";
      description = "Account the Bigscreen session logs in as. The module creates it.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.${cfg.user} = {
      isNormalUser = true;
      # Keep in sync with /run/user/2001 in AGENTS.md's HDR command.
      uid = 2001;
      # Not input, which would also open every evdev device to it.
      extraGroups = [ "uinput" ];
    };

    hardware.uinput.enable = true;

    services.desktopManager.plasma6.enable = true;

    services.displayManager = {
      sddm.enable = true;
      sessionPackages = [ cfg.package ];
      defaultSession = "plasma-bigscreen-wayland";
      autoLogin = {
        enable = true;
        inherit (cfg) user;
      };
    };

    environment.systemPackages = [
      # The session script and its KDED module start Bigscreen's helpers by bare name.
      cfg.package
      # The home screen header imports QML from these. plasma6 installs plasma-nm
      # only with NetworkManager.
      pkgs.kdePackages.plasma-nm
      pkgs.kdePackages.plasma-pa
      pkgs.kdePackages.kdeconnect-kde
    ];

    services.udev.packages = [ cfg.package ];
  };
}
