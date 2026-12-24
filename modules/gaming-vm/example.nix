# A machine with an iGPU for the host and a 7800 XT plus an NVMe drive for Windows.
# Take the IDs and addresses from `lspci -nn` on the machine itself.
{
  gamingVm = {
    enable = true;
    # A 7600X keeps cores 0-1 and their siblings 6-7.
    cpus = [
      2
      8
      3
      9
      4
      10
      5
      11
    ];
    vfioIds = [
      "1002:747e"
      "1002:ab30"
    ];
    devices = [
      "0000:03:00.0"
      "0000:03:00.1"
      "0000:04:00.0"
    ];
    bridge = "br0";
    lookingGlassMiB = 64;
  };

  networking.bridges.br0.interfaces = [ "enp10s0" ];
  networking.interfaces.br0.useDHCP = true;
}
