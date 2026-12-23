# A Kodi add-on, under Games and Programs, that streams Steam Big Picture from
# hades' Sunshine with Moonlight. cage shows Moonlight over Kodi and Kodi returns
# when the stream ends.
{ pkgs, ... }:
let
  # hades' VLAN 20 address, on agreus' own subnet.
  host = "10.0.69.69";
  namespace = "script.moonlight.hades";

  addonXml = ''
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <addon id="${namespace}" name="Steam on hades" version="1.0.0" provider-name="nixos">
      <requires>
        <import addon="xbmc.python" version="3.0.0"/>
      </requires>
      <extension point="xbmc.python.script" library="default.py">
        <provides>executable game</provides>
      </extension>
      <extension point="xbmc.addon.metadata">
        <summary lang="en_GB">Stream Steam Big Picture from hades</summary>
        <platform>linux</platform>
      </extension>
    </addon>
  '';

  defaultPy = ''
    import json
    import subprocess

    import xbmc


    def joystick(enabled):
        xbmc.executeJSONRPC(json.dumps({
            "jsonrpc": "2.0",
            "id": 1,
            "method": "Settings.SetSettingValue",
            "params": {"setting": "input.enablejoystick", "value": enabled},
        }))


    # Kodi would otherwise read the controller too, and quit after 30 minutes
    # without input of its own, which takes cage and Moonlight down with it.
    joystick(False)
    xbmc.executebuiltin("InhibitIdleShutdown(true)")
    try:
        subprocess.run(["${pkgs.moonlight-qt}/bin/moonlight", "stream", "${host}", "Steam Big Picture"])
    finally:
        xbmc.executebuiltin("InhibitIdleShutdown(false)")
        joystick(True)
  '';
in
{
  kodi.extraAddons = p: [
    (p.buildKodiAddon {
      pname = "moonlight-hades";
      version = "1.0.0";
      inherit namespace;
      src = pkgs.runCommand "moonlight-hades-src" { } ''
        mkdir $out
        cp ${pkgs.writeText "addon.xml" addonXml} $out/addon.xml
        cp ${pkgs.writeText "default.py" defaultPy} $out/default.py
      '';
    })
  ];

  environment.systemPackages = [ pkgs.moonlight-qt ];
}
