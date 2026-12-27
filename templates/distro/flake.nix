{
  inputs.unmango.url = "github:UnstoppableMango/nixos";

  outputs =
    { unmango, ... }:
    {
      # Builds on unmango's nixpkgs, which its CI builds the distro against.
      nixosConfigurations.HOSTNAME = unmango.inputs.nixpkgs.lib.nixosSystem {
        modules = [
          unmango.nixosModules.distro
          ./configuration.nix
          ./hardware-configuration.nix
        ];
      };
    };
}
