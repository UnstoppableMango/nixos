# A machine as the distro template sets it up, minus the installer's hardware-configuration.nix.
{
  networking.hostName = "example";
  boot.loader.systemd-boot.enable = true;
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "btrfs";
  };
  users.users.example = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };
  home-manager.users.example = { };
  system.stateVersion = "26.05";
}
