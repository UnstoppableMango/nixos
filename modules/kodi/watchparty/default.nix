# script.watchparty, under Videos > Add-ons: joins a WatchParty room and follows it.
{ lib, ... }:
{
  kodi.extraAddons = p: [
    (p.buildKodiAddon {
      pname = "watchparty";
      version = "0.1.0";
      namespace = "script.watchparty";
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.fileFilter (f: !f.hasExt "nix") ./.;
      };
      propagatedBuildInputs = [ p.websocket ];
    })
    # Plays the room's YouTube links.
    p.youtube
  ];
}
