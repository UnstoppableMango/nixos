# The only way an unstable package reaches a machine is `pkgs.unstable.<name>`,
# and each use says in a comment why the machine's own nixpkgs won't do.
# Never replace a top-level name here: that rebuilds everything depending on it.
{ inputs, ... }:
{
  nixpkgs.overlays = [
    (final: _: {
      unstable = import inputs.nixpkgs-unstable {
        inherit (final.stdenv.hostPlatform) system;
        inherit (final) config;
      };
    })
  ];
}
