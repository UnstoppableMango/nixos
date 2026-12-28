# nixos

[![CI](https://github.com/UnstoppableMango/nixos/actions/workflows/ci.yml/badge.svg)](https://github.com/UnstoppableMango/nixos/actions/workflows/ci.yml)
[![Hercules CI](https://hercules-ci.com/api/v1/site/github/account/UnstoppableMango/project/nixos/badge)](https://hercules-ci.com/github/UnstoppableMango/nixos)

My NixOS configurations for every machine I run, from a desktop to a rack of servers to a pile of Raspberry Pis.

Built as a flake with [flake-parts](https://flake.parts), with all machines managed as a single clan via [clan-core](https://clan.lol).
The `rosequartz` Kubernetes cluster that most of these machines belong to is defined in [cairn](https://github.com/UnstoppableMango/cairn) and wired up here through clan service instances.

## Hosts

| Host | Address | Hardware | Role |
| --- | --- | --- | --- |
| hades | `192.168.1.69`, `10.0.69.69` | ASUS ROG Strix X570-E, Ryzen 9 5900X, 32 GB, Radeon RX 7900 XTX | Desktop workstation |
| agreus | `10.0.69.187` | Lenovo ThinkCentre Tiny, i7-7700T, 16 GB | rosequartz worker, HTPC (Kodi) |
| pollux | `10.0.69.14` | Sandy Bridge i5-2500, 4 GB, legacy BIOS | rosequartz worker |
| castor | `10.0.69.13` | Sandy Bridge i5-2500, 4 GB, pollux's twin | rosequartz worker |
| zeus | `10.0.69.10` | ASRock EP2C602-4L/D16, dual Xeon E5-2670, 128 GB, legacy BIOS | rosequartz worker |
| gaea | `10.0.69.11` | Supermicro H11DSi-NT, EPYC 7502, 512 GB | rosequartz worker, attic cache and CI builder VMs |
| apollo | `10.0.69.12` | ASUS ROG Zenith Extreme Alpha, Threadripper 2950X, 32 GB, GTX 1060 | rosequartz GPU worker |
| vrk8s1 | `10.0.69.16` | GIGABYTE B550I AORUS PRO AX, Ryzen 7 5700G, 32 GB, RTX 2080 Ti | rosequartz GPU worker, living-room TV (Plasma Bigscreen) |
| pik8s1-2 | `10.0.69.101-102` | Raspberry Pi 4B, 4 GB | Pi-hole |
| pik8s3 | `10.0.69.103` | Raspberry Pi 4B, 4 GB | Gatus uptime checker and status display |
| pik8s4-5 | `10.0.69.104-105` | Raspberry Pi 4B, 4 GB | rosequartz etcd member |
| pik8s6 | `10.0.69.106` | Raspberry Pi 4B, 4 GB | Pi-hole |
| pik8s7-9 | `10.0.69.107-109` | Raspberry Pi 4B, 8 GB | rosequartz control plane |

Machine metadata (address, arch, role tags) comes from the shared [hosts](https://github.com/UnstoppableMango/hosts) flake rather than being defined here.
Physical topology, VLANs, and switch ports are in [NETWORK.md](./NETWORK.md).

## Usage

```sh
make build       # Build the configuration for the current hostname
make hades       # Build a named host (hades, agreus, pollux, castor, zeus, gaea)
make check       # nix flake check
make fmt         # Format every Nix file with nixfmt
make update      # Update all flake inputs
make system      # Update the local flake and rebuild/switch
```

Raspberry Pi images:

```sh
make sd-images      # Build SD card images for all nine Pis
make pik8s4-sd      # Build one image into bin/
make pik8s4-flash   # dd that image to $DISK (default /dev/sdi)
```

See the [Makefile](./Makefile) for the rest.

## Layout

- `flake.nix` - Entry point, wires up flake-parts and clan
- `clan.nix` - Clan membership, inventory tags, service instances, per-machine imports
- `machines/` - One `configuration.nix` and `disk-config.nix` per host
- `modules/` - Shared NixOS modules (`desktops`, `hardware`, `ceph`, `ssh`, `unifi`) and clan services under `service/`
- `clan/` - Cluster-level clan configuration
- `vars/` - Clan-generated vars, per-machine and shared (SSH keys, password hashes, PKI)
- `sops/` - SOPS secrets and age keys
- `scripts/` - Utility scripts
- `NETWORK.md` - VLANs, subnets, switch chain, per-host IP assignments

My home-manager configuration lives in a separate dotfiles flake and is pulled in as an input.

## Notes for agents

[AGENTS.md](./AGENTS.md) covers the module system, how each host is assembled, the flake inputs, and the constraints that are easy to break.
Read it before changing anything structural.

## License

[MIT](./LICENSE)
