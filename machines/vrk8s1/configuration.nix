{ pkgs, ... }:
{
  imports = [
    ../../modules/bigscreen
    ../../modules/ceph
    ../../modules/gpu-worker
    ../../modules/kodi
    ../../modules/steam
    ./disk-config.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";

  boot.loader = {
    efi.canTouchEfiVariables = true;
    systemd-boot.enable = true;
  };

  # https://nixos.wiki/wiki/Power_Management#systemd_sleep
  systemd.sleep.settings.Sleep = {
    AllowSuspend = "no";
    AllowHibernation = "no";
    AllowHybridSleep = "no";
    AllowSuspendThenHibernate = "no";
  };

  networking = {
    hostName = "vrk8s1";
    useDHCP = false;
  };

  hardware.facter.detected.dhcp.enable = false;

  # Wi-Fi is unused, and rtw89 is a suspect in its kernel panics.
  boot.blacklistedKernelModules = [ "rtw89_8852ce" ];

  # The DualShock 4 pairs through btusb, on the same card as the blacklisted Wi-Fi.
  hardware.bluetooth.enable = true;

  bigscreen.enable = true;

  # Kodi runs only when started from the home screen, so it is rarely up at 04:10.
  kodi = {
    user = "tv";
    desktopEntry = true;
    nightlyScan = false;
    webserverPort = 8089;
    jsonRpcPort = 9099;
    settings = {
      "videolibrary.updateonstartup" = "true";
      "musiclibrary.updateonstartup" = "true";
    };
  };

  # The living room's switch is unmanaged, so vrk8s1 tags VLAN 20 itself and the
  # managed port feeding that switch carries it tagged. The NIC takes no address
  # of its own. Type keeps the match off the VLAN, which shares the NIC's MAC.
  systemd.network.netdevs."20-cluster" = {
    netdevConfig = {
      Kind = "vlan";
      Name = "cluster";
    };
    vlanConfig.Id = 20;
  };

  systemd.network.networks."10-lan" = {
    matchConfig = {
      MACAddress = "10:ff:e0:6f:fe:ed";
      Type = "ether";
    };
    vlan = [ "cluster" ];
    linkConfig.RequiredForOnline = "carrier";
  };

  systemd.network.networks."20-cluster" = {
    matchConfig.Name = "cluster";
    address = [ "10.0.69.16/24" ];
    gateway = [ "10.0.69.1" ];
  };

  environment.systemPackages = with pkgs; [
    curl
    gitMinimal
  ];
}
