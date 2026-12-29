{
  description = "UnstoppableMango's NixOS configuration";

  # Also set here so evaluating from a fresh checkout or CI needs no nix.conf.
  nixConfig.extra-experimental-features = [ "pipe-operators" ];

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    nixpkgs-stable.url = "github:nixos/nixpkgs?ref=nixos-25.11";
    # Reaches machines only as `pkgs.unstable`, through modules/unstable.
    nixpkgs-unstable.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    systems.url = "github:UnstoppableMango/nix-systems";
    nixos-hardware.url = "github:nixos/nixos-hardware?ref=master";
    # Not following nixpkgs, so the Pi kernel comes prebuilt from its cache.
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/main";
    flake-parts.url = "github:hercules-ci/flake-parts";

    flake-utils = {
      url = "github:numtide/flake-utils";
      inputs.systems.follows = "systems";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "git+https://github.com/nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    nixos-anywhere = {
      url = "github:nix-community/nixos-anywhere";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.disko.follows = "disko";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    clan-core = {
      url = "https://git.clan.lol/clan/clan-core/archive/26.05.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs-stable";
      inputs.systems.follows = "systems";
      inputs.flake-parts.follows = "flake-parts";
      inputs.disko.follows = "disko";
      inputs.sops-nix.follows = "sops-nix";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    nixos-facter = {
      url = "github:nix-community/nixos-facter";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.disko.follows = "disko";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.flake-parts.follows = "flake-parts";
      inputs.systems.follows = "systems";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    gomod2nix = {
      url = "github:nix-community/gomod2nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };

    mynix = {
      url = "github:unstoppablemango/nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.gomod2nix.follows = "gomod2nix";
      inputs.systems.follows = "systems";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    cairn = {
      url = "github:UnstoppableMango/cairn";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.clan-core.follows = "clan-core";
    };

    # nixpkgs is left unfollowed so the agent is the build upstream caches.
    hercules-ci-agent = {
      url = "github:hercules-ci/hercules-ci-agent";
      inputs.flake-parts.follows = "flake-parts";
    };

    # Only its lib, for the gaming VM's domain XML.
    nixvirt = {
      url = "git+https://github.com/AshleyYakeley/NixVirt?ref=refs/tags/v0.6.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    kodi-addons = {
      url = "git+https://gitea.thecluster.io/kodi/addons";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.mangonix.follows = "mynix";
    };

    kodi-themes = {
      url = "git+https://gitea.thecluster.io/kodi/themes";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.mangonix.follows = "mynix";
    };

    hosts = {
      url = "github:UnstoppableMango/hosts";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.systems.follows = "systems";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    dotfiles = {
      url = "github:unstoppablemango/dotfiles";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.flake-utils.follows = "flake-utils";
      inputs.clan-core.follows = "clan-core";
      inputs.gomod2nix.follows = "gomod2nix";
      inputs.home-manager.follows = "home-manager";
      inputs.mynix.follows = "mynix";
      inputs.nixvim.follows = "nixvim";
      inputs.sops-nix.follows = "sops-nix";
      inputs.systems.follows = "systems";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.hosts.follows = "hosts";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;

      imports = with inputs; [
        systems.flakeModule or { }
        flake-parts.flakeModules.modules
        treefmt-nix.flakeModule
        disko.flakeModules.default
        cairn.flakeModules.default
        mynix.flakeModules.ci
      ];

      # Rebuilt whenever nixpkgs moves, so it gates nothing.
      ci.nightly.packages = [ "installer-iso" ];

      clan = {
        imports = [ (import ./clan.nix { inherit inputs; }) ];
      };

      # Also imported outside this clan, by a machine that only takes the module.
      flake.nixosModules.gaming-vm = import ./modules/gaming-vm { inherit (inputs) nixvirt; };
      flake.nixosModules.distro = import ./modules/distro {
        inherit (inputs.home-manager.nixosModules) home-manager;
        inherit (inputs.self.nixosModules) gaming-vm;
        homeModules = with inputs; [
          plasma-manager.homeModules.plasma-manager
          dotfiles.homeModules.dotfiles
          # Options dotfiles' modules set even when they are off.
          nixvim.homeModules.nixvim
          sops-nix.homeManagerModules.sops
          dotfiles.inputs.stylix.homeModules.stylix
          dotfiles.inputs.direnv-instant.homeModules.direnv-instant
        ];
      };

      flake.templates.distro = {
        path = ./templates/distro;
        description = "A machine running the distro";
      };

      cairn.clusters.rosequartz = import ./clan/rosequartz-cluster.nix;

      perSystem =
        {
          inputs',
          lib,
          pkgs,
          system,
          ...
        }:
        {
          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = with inputs; [
              dotfiles.overlays.default
            ];
          };

          packages = {
            # For hosts without a Nix-managed /etc (darter), copied into
            # /etc/brave/policies/managed/ by hand.
            brave-bookmarks-policy = pkgs.writeText "bookmarks.json" (
              builtins.toJSON { ManagedBookmarks = import ./modules/brave/bookmarks.nix; }
            );
            brave-certificates-policy = pkgs.writeText "certificates.json" (
              builtins.toJSON (import ./modules/brave/certificates.nix)
            );
          }
          // lib.optionalAttrs (system == "x86_64-linux") {
            # Boot it, then `clan machines install <name> --target-host root@<ip>`.
            installer-iso =
              (inputs.nixpkgs.lib.nixosSystem {
                modules = [
                  "${inputs.nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
                  {
                    nixpkgs.hostPlatform = system;
                    environment.systemPackages = [ pkgs.nixos-facter ];
                    users.users.root.openssh.authorizedKeys.keys = builtins.attrValues (import ./clan/ssh-keys.nix);
                  }
                ];
              }).config.system.build.isoImage;
          }
          # Hercules builds packages, so each machine of this system is one.
          //
            lib.mapAttrs'
              (name: machine: lib.nameValuePair "${name}-toplevel" machine.config.system.build.toplevel)
              (
                lib.filterAttrs (
                  _: machine: machine.config.nixpkgs.hostPlatform.system == system
                ) inputs.self.nixosConfigurations
              );

          # The gaming VM's and the distro's only machine outside this clan is somebody else's, so they are built here.
          checks = lib.optionalAttrs (system == "x86_64-linux") {
            gaming-vm =
              (inputs.nixpkgs.lib.nixosSystem {
                modules = [
                  inputs.self.nixosModules.gaming-vm
                  ./modules/gaming-vm/example.nix
                  {
                    nixpkgs.hostPlatform = system;
                    fileSystems."/" = {
                      device = "/dev/disk/by-label/nixos";
                      fsType = "ext4";
                    };
                    boot.loader.grub.device = "nodev";
                    system.stateVersion = "26.05";
                  }
                ];
              }).config.system.build.toplevel;

            distro =
              (inputs.nixpkgs.lib.nixosSystem {
                modules = [
                  inputs.self.nixosModules.distro
                  ./modules/distro/example.nix
                  { nixpkgs.hostPlatform = system; }
                ];
              }).config.system.build.toplevel;
          };

          devShells = {
            inherit (inputs'.dotfiles.devShells) default;
          };

          treefmt = {
            programs.nixfmt.enable = true;
          };
        };
    };
}
