# Kodi on the TV under cage, always up.
{
  config,
  pkgs,
  lib,
  ...
}:
{
  imports = [
    ../kodi
    ./moonlight.nix
  ];

  kodi = {
    user = "kodi";
    settings = {
      # Off, since every start wakes the TV over CEC. Written, not dropped,
      # because guisettings.xml keeps the old value.
      "powermanagement.shutdowntime" = "0";
      # The CEC adapter puts the TV in standby when the screensaver starts.
      "screensaver.time" = "15";
    };
  };

  users.users.kodi = {
    isNormalUser = true;
    # Pinned, since the slice cap below is named after it. Clear of 1001, the
    # default user of many images. NixOS never changes an existing uid, so a change
    # needs `usermod -u` with Kodi stopped.
    uid = 2000;
    # dialout reaches the Pulse-Eight CEC adapter, a USB modem at /dev/ttyACM*.
    extraGroups = [
      "audio"
      "dialout"
      "input"
      "render"
      "video"
    ];
  };

  services.cage = {
    enable = true;
    user = "kodi";
    program = "${config.kodi.package}/bin/kodi-standalone";
    extraArguments = [
      "-d"
      "-s"
    ];
  };

  # graphical.target would also start GDM onto the same tty.
  systemd.defaultUnit = lib.mkForce "multi-user.target";
  systemd.services.cage-tty1 = {
    wantedBy = lib.mkForce [ "multi-user.target" ];
    serviceConfig = {
      ExecStartPre = "-${lib.getExe config.kodi.applySettings}";
      Restart = "always";
      # Kodi aborts at start while no display is connected.
      RestartSec = 5;
      RestartSteps = 5;
      RestartMaxDelaySec = "5min";
      # cage waits for Kodi on SIGTERM without signalling it. Matching the name keeps
      # container processes sharing the uid out of it.
      ExecStop = "-${pkgs.procps}/bin/pkill -TERM -u kodi -x kodi.bin";
      TimeoutStopSec = 20;
      # Under memory pressure the kernel kills Kodi before any pod.
      OOMScoreAdjust = 500;
    };
  };

  # services.cage leaves restartIfChanged off, so a deploy reaches Kodi only here.
  systemd.services.htpc-kodi-restart = {
    description = "Restart Kodi nightly";
    startAt = "04:00";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.systemd}/bin/systemctl try-restart cage-tty1.service";
    };
  };

  # Capped rather than reserved from the kubelet, so the scheduler counts memory
  # Kodi has not grown into as free.
  systemd.slices."user-${toString config.users.users.kodi.uid}".sliceConfig = {
    MemoryMax = "2G";
    CPUWeight = 50;
  };

  hardware.graphics = {
    enable = true;
    extraPackages = [ pkgs.intel-media-driver ];
  };

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;

    # HDMI shares a card with the analog jack, and boots onto analog while the TV
    # is off. Preferring HDMI moves the card whenever the TV reports in. No profile
    # is remembered, since that would win over this preference.
    wireplumber.extraConfig."50-htpc-hdmi" = {
      "wireplumber.settings"."device.restore-profile" = false;
      "device.profile.priority.rules" = [
        {
          matches = [ { "device.name" = "~alsa_card.*"; } ];
          actions.update-props.priorities = [ "output:hdmi-stereo" ];
        }
      ];
    };
  };

  environment.systemPackages = [ pkgs.alsa-utils ];

  hardware.bluetooth.enable = true;
}
