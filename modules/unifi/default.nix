{
  pkgs,
  lib,
  config,
  ...
}:
{
  options.dotfiles.unifi.enable = lib.mkEnableOption "unifi controller";

  config = lib.mkIf config.dotfiles.unifi.enable {
    services.unifi = {
      enable = true;
      openFirewall = true;
      # 26.11 has 8.3.17, older than the 8.3.18 that last wrote the database.
      # TODO: back to pkgs.mongodb-ce once 26.11 has 8.3.18 or newer.
      mongodbPackage = pkgs.unstable.mongodb-ce;
    };

    # Prevent autostart at boot; manage manually with systemctl start/stop unifi
    systemd.services.unifi.wantedBy = lib.mkForce [ ];
  };
}
