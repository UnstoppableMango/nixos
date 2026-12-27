# Copy hardware-configuration.nix from /etc/nixos, and the values marked below from /etc/nixos/configuration.nix.
{
  networking.hostName = "HOSTNAME";
  time.timeZone = "America/Chicago"; # from the installer
  i18n.defaultLocale = "en_US.UTF-8"; # from the installer
  system.stateVersion = "26.05"; # from the installer, and never changed after

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # Windows sits on another drive's ESP. Find its handle with `map -c` in the EFI shell.
  # boot.loader.systemd-boot.edk2-uefi-shell.enable = true;
  # boot.loader.systemd-boot.windows."11".efiDeviceHandle = "HD1b";

  users.users.USERNAME = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
      "libvirtd"
    ];
  };
  home-manager.users.USERNAME = { };

  # Lets `nh os switch --update` run with no arguments.
  programs.nh.flake = "/home/USERNAME/nixos";

  # Fill in from `lspci -nn`, as in the gaming VM's example.nix.
  # gamingVm = {
  #   enable = true;
  #   cpus = [ 2 8 3 9 4 10 5 11 ];
  #   vfioIds = [ "1002:747e" "1002:ab30" ];
  #   devices = [ "0000:03:00.0" "0000:03:00.1" "0000:04:00.0" ];
  #   bridge = "br0";
  # };
  # networking.bridges.br0.interfaces = [ "enp10s0" ];
  # networking.interfaces.br0.useDHCP = true;
}
