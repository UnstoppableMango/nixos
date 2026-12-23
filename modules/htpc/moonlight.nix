# A Kodi add-on, under Games and Programs, that streams Steam Big Picture from
# hades' Sunshine with Moonlight. cage shows Moonlight over Kodi and Kodi returns
# when the stream ends.
{ pkgs, ... }:
let
  # hades' VLAN 20 address, on agreus' own subnet.
  host = "10.0.69.69";
  # agreus' HDMI 1.4 port gives 4K only at 30 Hz, and frame rate matters more in
  # games. Back to 4K once a DisplayPort to HDMI 2.0 adapter drives the TV.
  streamMode = "1920x1080@60Hz";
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


    def randr(*args):
        return subprocess.run(["${pkgs.wlr-randr}/bin/wlr-randr", *args], capture_output=True, text=True)


    # cage keeps one mode for every window, so the stream gets Kodi's unless
    # the output is switched for it.
    output = next(o for o in json.loads(randr("--json").stdout) if o["enabled"])
    mode = next(m for m in output["modes"] if m["current"])
    randr("--output", output["name"], "--mode", "${streamMode}")


    # Kodi would otherwise read the controller too, and quit after 30 minutes
    # without input of its own, which takes cage and Moonlight down with it.
    joystick(False)
    xbmc.executebuiltin("InhibitIdleShutdown(true)")
    try:
        subprocess.run(["${pkgs.moonlight-qt}/bin/moonlight", "stream", "${host}", "Steam Big Picture", "--quit-after", "--1080", "--fps", "60", "--bitrate", "40000"])
    finally:
        randr("--output", output["name"], "--mode", f"{mode['width']}x{mode['height']}@{mode['refresh']}Hz")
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
