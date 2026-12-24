# A Windows guest with a passed-through GPU, shown on the host through Looking Glass.
{ nixvirt }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.gamingVm;
  libvirtd = config.virtualisation.libvirtd;

  looking-glass-client = pkgs.callPackage ./looking-glass.nix { };
  kvmfr = config.boot.kernelPackages.kvmfr.override { inherit looking-glass-client; };

  # "0000:03:00.0" -> libvirt's PCI address attributes.
  pciAddress =
    addr:
    let
      parts = builtins.match "([0-9a-f]{4}):([0-9a-f]{2}):([0-9a-f]{2})\\.([0-7])" addr;
      at = i: lib.fromHexString (builtins.elemAt parts i);
    in
    assert lib.assertMsg (parts != null) "gamingVm: bad PCI address ${addr}";
    {
      type = "pci";
      domain = at 0;
      bus = at 1;
      slot = at 2;
      function = at 3;
    };

  windows = nixvirt.lib.domain.templates.windows {
    inherit (cfg) name uuid;
    vcpu.count = builtins.length cfg.cpus;
    memory = {
      count = cfg.memory;
      unit = "GiB";
    };
    nvram_path = "/var/lib/libvirt/qemu/nvram/${cfg.name}_VARS.fd";
    install_vol = cfg.installIso;
    # virtio-net's driver, and virtio-blk's when Windows is on an image.
    install_virtio = true;
    virtio_video = false;
  };

  # Shallow merges: each attribute set here replaces the template's whole.
  domain = windows // {
    cpu = {
      mode = "host-passthrough";
      check = "none";
      topology = {
        sockets = 1;
        dies = 1;
        cores = builtins.length cfg.cpus / 2;
        threads = 2;
      };
      feature = [
        {
          policy = "require";
          name = "topoext";
        }
      ];
    };
    cputune.vcpupin = lib.imap0 (vcpu: cpu: {
      inherit vcpu;
      cpuset = toString cpu;
    }) cfg.cpus;
    devices = windows.devices // {
      emulator = "${libvirtd.qemu.package}/bin/qemu-system-x86_64";
      disk =
        lib.optional (cfg.disk != null) {
          type = "file";
          device = "disk";
          driver = {
            name = "qemu";
            type = "raw";
            cache = "none";
            io = "native";
            discard = "unmap";
          };
          source.file = cfg.disk.path;
          target = {
            dev = "vda";
            bus = "virtio";
          };
        }
        ++ windows.devices.disk;
      interface = {
        model.type = "virtio";
      }
      // (
        if cfg.bridge == null then
          {
            type = "network";
            source.network = "default";
          }
        else
          {
            type = "bridge";
            source.bridge = cfg.bridge;
          }
      );
      hostdev = map (addr: {
        mode = "subsystem";
        type = "pci";
        managed = true;
        source.address = pciAddress addr;
      }) cfg.devices;
      # The fallback display Looking Glass docs recommend; the guest GPU drives the real one.
      video.model = {
        type = "vga";
        primary = true;
      };
      memballoon.model = "none";
    };
    qemu-commandline.arg = [
      { value = "-device"; }
      { value = "{'driver':'ivshmem-plain','id':'shmem0','memdev':'looking-glass'}"; }
      { value = "-object"; }
      {
        value = "{'qom-type':'memory-backend-file','id':'looking-glass','mem-path':'/dev/kvmfr0','size':${
          toString (cfg.lookingGlassMiB * 1024 * 1024)
        },'share':true}";
      }
    ];
  };
in
{
  options.gamingVm = with lib; {
    enable = mkEnableOption "the Windows gaming VM";
    name = mkOption {
      type = types.str;
      default = "windows";
    };
    uuid = mkOption {
      type = types.str;
      default = "5c3d6e1a-8f4b-4f2e-9a7d-2b1c0e9f6a31";
    };
    memory = mkOption {
      type = types.ints.positive;
      default = 16;
      description = "Guest RAM in GiB.";
    };
    cpus = mkOption {
      type = types.listOf types.ints.unsigned;
      example = [
        2
        8
        3
        9
      ];
      description = "Host CPUs to pin, as SMT sibling pairs: core, sibling, core, sibling.";
    };
    vfioIds = mkOption {
      type = types.listOf types.str;
      example = [
        "1002:747e"
        "1002:ab30"
      ];
      description = ''
        vendor:device IDs bound to vfio-pci at boot: the guest GPU and its audio function.
        Every device with these IDs is bound, so they must not match the host GPU.
      '';
    };
    devices = mkOption {
      type = types.listOf types.str;
      example = [
        "0000:03:00.0"
        "0000:03:00.1"
      ];
      description = "PCI addresses passed to the guest: the guest GPU's functions, and an NVMe drive if Windows has one.";
    };
    disk = mkOption {
      type = types.nullOr (
        types.submodule {
          options = {
            path = mkOption {
              type = types.str;
              default = "/var/lib/gaming-vm/${cfg.name}.img";
            };
            size = mkOption {
              type = types.str;
              default = "256G";
            };
          };
        }
      );
      default = null;
      description = "A raw image for Windows, made sparse on first start. Null when Windows is on a passed-through NVMe.";
    };
    installIso = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Path to a Windows 11 ISO, attached until Windows is installed.";
    };
    bridge = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Host bridge to put the guest on the LAN with. Null uses libvirt's NAT network.";
    };
    lookingGlassMiB = mkOption {
      type = types.ints.positive;
      default = 128;
      description = "Looking Glass shared memory: 32 for 1080p, 64 for 1440p, 128 for 4K.";
    };
  };

  config = lib.mkIf cfg.enable {
    boot = {
      kernelParams = [
        "iommu=pt"
        "vfio-pci.ids=${lib.concatStringsSep "," cfg.vfioIds}"
      ];
      # vfio-pci has to claim the guest GPU before a GPU driver can.
      initrd.kernelModules = lib.mkBefore [
        "vfio_pci"
        "vfio"
        "vfio_iommu_type1"
      ];
      extraModulePackages = [ kvmfr ];
      kernelModules = [ "kvmfr" ];
      extraModprobeConfig = ''
        softdep amdgpu pre: vfio-pci
        softdep nouveau pre: vfio-pci
        softdep nvidia pre: vfio-pci
        options kvmfr static_size_mb=${toString cfg.lookingGlassMiB}
      '';
    };

    services.udev.extraRules = ''
      SUBSYSTEM=="kvmfr", GROUP="kvm", MODE="0660", TAG+="uaccess"
    '';

    virtualisation.libvirtd = {
      enable = true;
      qemu.swtpm.enable = true;
      qemu.verbatimConfig = ''
        namespaces = []
        cgroup_device_acl = [
          "/dev/null", "/dev/full", "/dev/zero",
          "/dev/random", "/dev/urandom",
          "/dev/ptmx", "/dev/kvm", "/dev/userfaultfd",
          "/dev/kvmfr0"
        ]
      '';
    };

    environment.systemPackages = [ looking-glass-client ];

    # A nested subvolume on btrfs, so snapshots of / leave it out; No_COW, since CoW fragments disk images.
    systemd.tmpfiles.rules = lib.optionals (cfg.disk != null) [
      "v ${dirOf cfg.disk.path} 0700 root root -"
      "h ${dirOf cfg.disk.path} - - - - +C"
    ];

    # `virsh define` rather than NixVirt's module, which deletes every domain it was not given.
    systemd.services.gaming-vm-define = {
      after = [ "libvirtd.service" ];
      requires = [ "libvirtd.service" ];
      wantedBy = [ "multi-user.target" ];
      path = [ libvirtd.package ];
      serviceConfig.Type = "oneshot";
      script =
        lib.optionalString (cfg.disk != null) ''
          [ -e ${cfg.disk.path} ] || truncate -s ${cfg.disk.size} ${cfg.disk.path}
        ''
        + lib.optionalString (cfg.bridge == null) ''
          virsh net-autostart default
          virsh net-start default || true
        ''
        + ''
          virsh define ${nixvirt.lib.domain.writeXML domain}
        '';
    };
  };
}
