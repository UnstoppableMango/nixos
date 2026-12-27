# Kodi with the copyparty sources, its web server and a nightly library scan.
{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.kodi;
  user = config.users.users.${cfg.user};
  userdata = "${user.home}/.kodi/userdata";

  # Each source's content type lives in Kodi's database, set once from "Set content".
  sources = {
    video = [
      "movies"
      "movies4k"
      "tv"
      "tv4k"
      "anime"
      "youtube"
    ];
    music = [ "music" ];
  };
  source = dir: ''
    <source>
      <name>${dir}</name>
      <path pathversion="1">davs://copyparty.thecluster.lan/${dir}/</path>
      <allowsharing>true</allowsharing>
    </source>
  '';
  sourcesXml = pkgs.writeText "sources.xml" ''
    <sources>
    ${lib.concatMapAttrsStringSep "\n" (
      type: dirs: "<${type}>\n${lib.concatMapStrings source dirs}</${type}>"
    ) sources}
    </sources>
  '';
  # Kodi reads the JSON-RPC TCP port only from here, never from guisettings.xml.
  advancedSettingsXml = pkgs.writeText "advancedsettings.xml" ''
    <advancedsettings version="1.0">
      <jsonrpc>
        <tcpport>${toString cfg.jsonRpcPort}</tcpport>
      </jsonrpc>
    </advancedsettings>
  '';

  webserverPassword = config.clan.core.vars.generators.kodi-webserver.files.password.path;

  # applySettings writes only kodi.user's userdata.
  withSettings =
    name:
    pkgs.writeShellScriptBin name ''
      if [ "$(${lib.getExe' pkgs.coreutils "id"} -un)" = ${lib.escapeShellArg cfg.user} ]; then
        ${lib.getExe cfg.applySettings} || true
      fi
      exec ${lib.getExe' cfg.package name} "$@"
    '';
  kodiCommand = withSettings "kodi";
  # Earlier paths win, so these replace the package's.
  launcher = pkgs.symlinkJoin {
    name = "kodi-launcher";
    paths = [
      kodiCommand
      (withSettings "kodi-standalone")
      cfg.package
    ];
    postBuild = ''
      rm -r $out/share/applications
      mkdir $out/share/applications
      sed 's|^Exec=kodi|Exec=${lib.getExe kodiCommand}|' \
        ${cfg.package}/share/applications/kodi.desktop >$out/share/applications/kodi.desktop
    '';
  };
in
{
  imports = [ ./watchparty ];

  options.kodi = {
    user = lib.mkOption {
      type = lib.types.str;
      example = "kodi";
      description = "Existing account that runs Kodi and owns its userdata.";
    };

    package = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      # The copy in Kodi's repository fails to import against urllib3 2.x.
      default = pkgs.kodi-wayland.withPackages (
        p:
        [
          p.jellyfin
          p.joystick
          p.plex-for-kodi
        ]
        ++ cfg.extraAddons p
      );
    };

    extraAddons = lib.mkOption {
      type = lib.types.functionTo (lib.types.listOf lib.types.package);
      default = _: [ ];
      description = "More add-ons for `package`, picked from the kodiPackages set it is given.";
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "guisettings.xml values, by setting id, that `applySettings` writes.";
    };

    applySettings = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Writes `settings` and the web server password into guisettings.xml. Run it before each start of Kodi.";
      default = pkgs.writeShellApplication {
        name = "kodi-settings";
        runtimeInputs = [ pkgs.xmlstarlet ];
        text = ''
          f=${userdata}/guisettings.xml
          [ -s "$f" ] || printf '<settings version="2">\n</settings>\n' >"$f"
          set_setting() {
            xmlstarlet ed -L \
              -d "/settings/setting[@id='$1']" \
              -s /settings -t elem -n setting -v "$2" \
              -i '/settings/setting[last()]' -t attr -n id -v "$1" \
              "$f"
          }
          ${lib.concatMapAttrsStringSep "\n" (
            id: value: "set_setting ${lib.escapeShellArg id} ${lib.escapeShellArg value}"
          ) cfg.settings}

          # xmlstarlet does not escape &, which would start an entity.
          if [ -r ${webserverPassword} ]; then
            password=$(cat ${webserverPassword})
            set_setting services.webserverpassword "''${password//&/&amp;}"
          fi
        '';
      };
    };

    desktopEntry = lib.mkEnableOption "Kodi in the application menu, with `kodi` and `kodi-standalone` commands that run `applySettings` before each start by `user`";

    webserverPort = lib.mkOption {
      type = lib.types.port;
      default = 8080;
      description = "Port of Kodi's web server, which also serves JSON-RPC over HTTP.";
    };

    jsonRpcPort = lib.mkOption {
      type = lib.types.port;
      default = 9090;
      description = "Port of Kodi's JSON-RPC TCP server, which remote-control apps use.";
    };

    nightlyScan = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Rescan the libraries at 04:10 through the web server, which needs Kodi running at that hour. A Kodi that is not can set `videolibrary.updateonstartup` and `musiclibrary.updateonstartup` instead, unless it restarts often, since each start then rescans.";
    };
  };

  config = {
    environment.systemPackages = lib.mkIf cfg.desktopEntry [ launcher ];

    # Kodi rewrites guisettings.xml on exit, so these are set before each start.
    kodi.settings = {
      "services.webserver" = "true";
      "services.webserverauthentication" = "true";
      "services.webserverusername" = "kodi";
      "services.webserverport" = toString cfg.webserverPort;
    };

    # For Kore: `clan vars get <machine> kodi-webserver/password`.
    clan.core.vars.generators.kodi-webserver = {
      files.password = {
        secret = true;
        owner = cfg.user;
      };
      runtimeInputs = [
        pkgs.coreutils
        pkgs.pwgen
      ];
      script = ''
        pwgen -s 32 1 | tr -d '\n' > "$out/password"
      '';
    };

    systemd.tmpfiles.rules = [
      "d ${user.home}/.kodi 0755 ${cfg.user} ${user.group} -"
      "d ${userdata} 0755 ${cfg.user} ${user.group} -"
      "L+ ${userdata}/sources.xml - - - - ${sourcesXml}"
      "e ${user.home}/kodi_crashlog-*.log - - - 7d"
      "L+ ${userdata}/advancedsettings.xml - - - - ${advancedSettingsXml}"
    ];

    systemd.services.kodi-scan = lib.mkIf cfg.nightlyScan {
      description = "Scan Kodi's libraries for new media";
      startAt = "04:10";
      path = with pkgs; [
        coreutils
        curl
      ];
      serviceConfig.Type = "oneshot";
      # On stdin, since other users can read the command line.
      script = ''
        for method in VideoLibrary.Scan AudioLibrary.Scan; do
          printf 'user = "kodi:%s"\n' "$(cat ${webserverPassword})" |
            curl -sSf -K - -H 'Content-Type: application/json' \
              -d "{\"jsonrpc\":\"2.0\",\"method\":\"$method\",\"id\":1}" \
              http://127.0.0.1:${toString cfg.webserverPort}/jsonrpc
          echo
        done
      '';
    };

    networking.firewall.allowedTCPPorts = [
      cfg.webserverPort
      cfg.jsonRpcPort
    ];
  };
}
