# AGENTS.md

This file provides guidance to AI agents when working with code in this repository.

## Commands

- `make build` - Build configuration for current hostname
- `make hades` / `make agreus` - Build a specific host configuration
- `make iso` - Build a generic hybrid BIOS/UEFI installer ISO (`bin/installer.iso`) for onboarding a machine with `clan machines install`
- `make <host>-iso` - Build an x86_64 host's own config as an installer ISO; it runs that host's services on the live image
- `make check` - Run `nix flake check` locally
- `make fmt` / `make format` - Format all Nix files with nixfmt
- `make update` - Update all flake inputs
- `make system` - Update the local flake and rebuild/switch (`sudo nixos-rebuild switch --flake /etc/nixos --cores 12`)
- `make sd-images` / `make pik8sN-sd` - Build Pi images (nixos-raspberrypi's sd-image, 1024 MiB firmware partition)
- `make pik8sN-flash` - Write a Pi image to `$DISK` (default `/dev/sdi`).
  The Pis boot from a USB SSD with no SD card, so `$DISK` is the SSD attached to the workstation.
- `nix flake check --all-systems` - Checks every system, where CI checks only x86_64-linux

## Architecture

This is a NixOS configuration flake using **flake-parts** and **clan-core** for modular organization.
All machines (hades, agreus, pollux, castor, zeus, gaea, apollo, vrk8s1, pik8s1–9) are clan-managed and configured via `clan.nix`, which holds the inventory (machine tags, service instances) and per-machine `imports`/overrides.
Each machine's NixOS config lives under `machines/<name>/configuration.nix`.

### Module System

Plain NixOS modules live under `modules/` and are composed into machine configs via direct `imports`.
Clan service modules (role-based, multi-machine) live under `modules/service/` and are registered as clan inventory modules in `clan.nix`.
Modules every machine needs (`modules/disk-push`, `modules/dns`, `modules/gc`, `modules/nix`, `modules/pki`, `modules/unstable`) are not imported per machine: the `base` instance in `clan.nix` attaches them to every inventory member through its `tags.all` role, the same way the `clan-cache` instance attaches `modules/cache`.

The `rosequartz` Kubernetes cluster (control plane and workers listed in `clan/rosequartz-cluster.nix`) is **not** defined in this repo.
It runs on [cairn](https://github.com/UnstoppableMango/cairn), a library flake that registers one clan service per cluster component (`@UnstoppableMango/{pki,etcd,apiserver,kubelet,loadbalancer,network,kubeconfig,inoculant,coredns,flux}`).
`clan.nix` declares a `rosequartz-<component>` instance per service with `module.input = "cairn"`; the services coordinate via clan exports.
Cairn's `docs/USAGE.md` and per-service `modules/service/<name>/README.md` are the reference for their options.

Cluster PKI predates cairn, so the `pki` instance sets `roles.node.settings.generatorPrefix = "rosequartz"`, which keeps every existing `vars/{shared,per-machine}/*/rosequartz-*` generator (and the CA behind them) resolving unchanged.
Leaving it at cairn's `"cairn"` default would mint a parallel CA and cert set and take the cluster down.

The apiserver signs service-account tokens with the public issuer `https://unmangocrl.blob.core.windows.net/oidc/rosequartz`, whose discovery documents are static files in [pki](https://github.com/UnstoppableMango/pki) (`oidc/rosequartz/`), so Entra can verify them for workload identity federation.
It still accepts the old `https://kubernetes.default.svc` issuer.
A future issuer change takes the same two steps: every apiserver accepts the new issuer first, then a second deploy makes it the signer.
Entra verifies against that published JWKS, so rotating the `rosequartz-sa` key needs an overlap: publish a JWKS holding both public keys (copied from `kubectl get --raw /openid/v1/jwks` into that repo's `oidc/rosequartz/openid/v1/jwks`) before the apiserver signs with the new key, and drop the old key only after the tokens it signed have expired.

**How hades is assembled** (see `clan.nix` → `machines.hades`):
```nix
hades = {
  clan.core.deployment.requireExplicitUpdate = true;
  clan.core.networking.targetHost = "root@${managed.hades.ip}";
  imports = with inputs; [
    nixos-hardware.nixosModules.asus-rog-strix-x570e
    nixos-hardware.nixosModules.common-pc-ssd
    { nixpkgs.overlays = [ dotfiles.overlays.default ]; }
    ./machines/hades/configuration.nix
  ];
};
```
`machines/hades/configuration.nix` itself imports `../../modules/desktops`, `../../modules/ssh`, and `../../modules/unifi`.

Other machines (agreus, pollux, castor, zeus, gaea, apollo, vrk8s1, pik8s1–9) follow the same pattern with a thinner `imports` list, since they don't need desktop/hardware-preset modules.

### Directory Layout

- `flake.nix` - Entry point; imports flake-parts modules; clan config via `./clan.nix`
- `machines/` - Per-machine `configuration.nix` for every host (hades, agreus, pollux, castor, zeus, gaea, apollo, vrk8s1, pik8s1–9)
- `modules/` - Shared NixOS modules imported by machine configs:
  - `bigscreen/` - Plasma Bigscreen, Plasma's TV shell, on vrk8s1's TV: SDDM logs in the `bigscreen.user` account (default `tv`, uid 2001, created by the module) to the `plasma-bigscreen-wayland` session, and the normal `plasma` Wayland session stays in SDDM for manual logins.
    nixpkgs packages Bigscreen but has no option for it, so the module registers the session itself and installs `plasma-nm`, `plasma-pa` and `kdeconnect-kde`, whose QML the home screen header imports; NixOS adds `plasma-nm` only with NetworkManager.
    SDDM does not log back in after a logout, so the `tv` account, which has no password, returns only with a restart of `display-manager.service` or a reboot.
    KWin keeps output settings per user in `~/.config/kwinoutputconfig.json` and starts on the TV's preferred mode, so HDR is turned on once per account: in System Settings, or for `tv` over SSH with `sudo -u tv XDG_RUNTIME_DIR=/run/user/2001 WAYLAND_DISPLAY=wayland-0 kscreen-doctor output.1.hdr.enable output.1.wcg.enable`.
  - `steam/` - Steam (vrk8s1), plus a `Steam Big Picture` launcher, since Steam's own entry opens the desktop client.
    Its unfree packages are allowed by name with `nixpkgs.config.allowUnfreePackages`, which merges across modules, unlike the single `allowUnfreePredicate` in `gpu-worker/`.
  - `brave/` - Brave enterprise policy at `/etc/brave/policies/managed/`, currently just the `thecluster` managed-bookmarks folder.
    Brave itself is installed by the dotfiles repo's home-manager configuration; policy lives in `/etc`, which home-manager cannot write, so it is supplied here.
    The bookmark list is a plain data file (`modules/brave/bookmarks.nix`) shared with the `brave-bookmarks-policy` package in `flake.nix`, so darter, which is not a clan machine and has no Nix-managed `/etc`, installs the same file with `sudo install -Dm644 "$(nix build --no-link --print-out-paths github:UnstoppableMango/nixos#brave-bookmarks-policy)" /etc/brave/policies/managed/bookmarks.json`.
    `certificates.nix` is the `CACertificates` policy carrying the same root as `pki/`, since Chromium on Linux ignores the system bundle; darter installs it the same way from `#brave-certificates-policy` as `certificates.json`.
  - `pki/` - Trusts the UnMango Root CA G2 from [pki](https://github.com/UnstoppableMango/pki) system-wide; `ca.pem` is a copy of that repo's `certs/ca.pem`.
    Every `*.thecluster.lan` cert chains to it through UnMango Private CA 01.
    `thecluster-lan-nginx-ca.pem` is the pre-ceremony CA, trusted on every machine alongside it until the-cluster's gateway serves the new chain.
  - `distro/` - The distro (`nixosModules.distro`, `distro.*`), a Plasma desktop for a coworker's machine outside the clan, which imports it from its own flake made from `templates.distro`; the `distro` check builds it from `example.nix`.
    Each part (`plasma`, `theme`, `shell`, `browsers`, `apps`, `gaming`) has an enable, on by default, which the owner turns off to take that part over.
    `home.nix` reaches every account in `home-manager.users` through `home-manager.sharedModules` and turns on dotfiles' `dotfiles.zsh` and `dotfiles.zen`; it imports the modules whose options dotfiles' modules set even when off, and Home Manager keeps its own pkgs, since dotfiles' modules add overlays.
    The look is Sweet (`sweet-nova`, the only Sweet package with Plasma parts), Candy icons and Kvantum, set through plasma-manager; the panel stays Plasma's default.
    See `docs/adr/0002-distro-for-machines-outside-the-clan.md`.
  - `gaming-vm/` - A Windows gaming VM (`gamingVm.*`), exported as `nixosModules.gaming-vm` for a coworker's machine outside the clan, which the `gaming-vm` check builds from `example.nix`.
    The guest GPU is bound to vfio-pci at boot, since RDNA3 cards often need a cold boot after a reset; no clan machine imports it yet.
    The picture comes through Looking Glass B8-rc1 over KVMFR; nixpkgs has B7, which B8 cannot talk to, so the Windows side needs the B8-rc1 IDD.
    The domain is NixVirt XML loaded with `virsh define`, because NixVirt's module deletes every domain it was not given.
    Vanguard (Valorant) refuses VMs, and hiding the hypervisor from it is out of scope.
  - `gpu-worker/` - An NVIDIA GPU for rosequartz pods (apollo, vrk8s1): the driver with persistenced, the container toolkit's CDI devices, and the `nvidia` containerd handler behind the-cluster's RuntimeClass.
    It defaults to the open kernel module, which needs Turing or newer, so apollo's Pascal card overrides it to the proprietary 580 branch.
  - `ceph-cluster-network/` - Ceph's cluster network on the SFP+ aggregator (`cephClusterNetwork.*`): a macvlan shim holding the host's `10.0.70.0/24` address, and multus as the host CNI plugin wrapping flannel, so Rook's OSD pods get a macvlan interface from the host's `host-local` range.
    multus runs from NixOS rather than its DaemonSet because the kubelet module relinks `/opt/cni/bin` on every start and `/etc/cni/net.d` is a store path.
    Addresses per host are in `NETWORK.md`.
  - `gc/` - Weekly `nh clean` (keeps the last 5 generations and anything under 14 days), attached to every machine by the `base` instance.
  - `desktops/` - Desktop environment modules (currently GNOME only)
  - `hardware/` - Hardware-specific modules (currently NVIDIA config)
  - `htpc/` - Kodi under the cage kiosk compositor on agreus, always running, usually with the TV off.
    It imports `kodi/` for the `kodi` account and adds only what is particular to agreus.
    Kodi idles rather than quitting, since each start wakes the TV over CEC, and its screensaver puts the TV in standby after 15 minutes, set in the CEC adapter's settings in Kodi's UI; a 04:00 restart is when a deploy reaches a running Kodi, since `services.cage.restartIfChanged` is off.
    Capped in kodi's user slice (`user-2000.slice`, named after its pinned uid) and not reserved from the kubelet, so the scheduler counts the memory Kodi has not grown into as free.
    Its "Steam on hades" add-on (`moonlight.nix`, under Games and Programs) streams Steam Big Picture from hades' Moonshine with Moonlight, which cage shows over Kodi until the stream ends; Moonlight is paired once by hand, since Moonshine keeps paired clients as state.
    Audio goes to the TV over HDMI, which shares a card with the analog jack; a WirePlumber rule prefers the `output:hdmi-stereo` profile so the card moves to it whenever the TV comes on, since it boots onto analog while the TV is off.
  - `kodi/` - The Kodi setup shared by every machine that runs it, for the existing account in `kodi.user`.
    It owns the Kodi package with its add-ons (`kodi.package`), the copyparty sources, the web server and its firewall ports, and the 04:10 library rescan; it does not start Kodi.
    `kodi.applySettings` writes `kodi.settings` into `guisettings.xml`, along with the web server login (user `kodi` and the `kodi-webserver` var's password), and must run before each start, since Kodi rewrites that file on exit.
    `kodi.webserverPort` and `kodi.jsonRpcPort` (8080 and 9090 by default, 8089 and 9099 on vrk8s1) set the web server port and the JSON-RPC TCP port that remote-control apps use; Kodi reads the second only from `advancedsettings.xml`, which the module links from the store, so changes made there by hand do not persist.
    `kodi.desktopEntry` installs Kodi with a desktop entry and `kodi` and `kodi-standalone` commands, which all run `kodi.applySettings` first when started by `kodi.user` and start plain Kodi for anyone else, since only that account's userdata gets the settings; vrk8s1's `tv` account starts Kodi that way from the Bigscreen home screen, which lists every installed desktop entry.
    The 04:10 JSON-RPC call (`kodi-scan.service`) rescans the video and music libraries, since Kodi cannot watch copyparty for new files; which content type each source holds is set once in Kodi's UI and lives in its database.
    It reaches only a running Kodi, so `kodi.nightlyScan = false` turns it off on vrk8s1, where Kodi is usually closed and rescans on each start through the `videolibrary.updateonstartup` and `musiclibrary.updateonstartup` settings instead.
    agreus keeps the timer, since its Kodi is always running.
    Media sources are WebDAV shares from copyparty in the-cluster (`apps/media`), written to a store-linked `sources.xml`, so sources added in Kodi's UI do not persist.
    `watchparty/` is a WatchParty add-on (Videos > Add-ons) that joins a room by link and follows its video, position and pause, never controlling the room; it plays direct links, HLS and YouTube (through the YouTube add-on), not screen shares, file shares or the virtual browser.
    `watchparty.py` holds the server's protocol, socket.io 4 over a websocket, and imports nothing from Kodi.
  - `kiosk/` - A web page in Firefox kiosk mode under cage, always on, on pik8s3's display, where it shows the `uptime/` status page.
    Its user slice is capped at `kiosk.memoryMax`; on a Kubernetes node, reserve that much from the kubelet.
  - `uptime/` - Gatus on pik8s3, outside rosequartz, so something still reports the cluster down while it is down.
    It checks the apiserver VIP, each apiserver and etcd member, the gateway, every resolver, and the services listed in `uptime.services` (Nextcloud's `status.php`), and pings every clan machine; `clan.nix` fills the machine, apiserver and etcd lists from the inventory and `clan/rosequartz-cluster.nix`.
    The status page is on port 8080, open on the LAN, and keeps 30 days of history in sqlite.
    nginx fronts it and accepts pushes only over TLS on 8443, with a self-signed cert from the shared `uptime-tls` var that pushers pin.
    Hercules' API and failing or missed pushes to its external endpoints (`uptime.pushes`) page through ntfy.sh, on the topic in pik8s3's `uptime-ntfy` var.
    Every clan machine pushes free space on `/` to `disk_<machine>` through `disk-push/`, which the `base` instance attaches.
  - `disk-push/` - A five-minute timer pushing free space on `/` to Gatus, failing under 10% free; the push token is the shared `uptime-push` var.
    `clan.nix` adds the clan vars; the VMs on gaea import the push alone.
  - `attic/` - The attic binary cache in a microVM on gaea (cloud-hypervisor, no virtiofs), on the `vms/attic` logical volume, which the guest formats on first boot and mounts at `/var/lib`.
    The cache is `thecluster`, public for pulls, at `http://10.0.69.11:8080/thecluster`; paths go 90 days after last access.
    A second cache, `private`, refuses anonymous pulls and signs with the same key.
    Its secrets are gaea's clan vars: `attic-signing` (the key both caches sign with, set into atticd's database at every boot, its public half committed), `attic-token-key` (signs every token, so replacing it revokes them all), `attic-push-token` (pull and push on `thecluster` only, for the builder VM) and `attic-runner-token` (pull and push on `private` only, for the Gitea runner).
    The VM pushes free space on `/var/lib` to `attic_disk`, failing under 15%; addresses and the firewall rules are in `NETWORK.md`.
  - `builder/` - The builder microVM on gaea: its own nix-daemon and one Hercules CI agent per account, with `/nix` on the `vms/builder` logical volume.
    The store is an overlay over the system closure with a persistent database, so each boot runs `nix-store --verify --repair` to drop or refetch paths an earlier closure carried.
    It holds attic's push token, given to effects only on a default branch as the `attic` secret, and no signing key; `clan.nix` imports the upstream agent module into it.
    It pushes agent liveness to `builder_agents` and free space on `/nix` to `builder_disk`.
    An hourly `builder-gc` stops both agents below 15% free on `/nix`, collects until 35% is free with nothing rooted, starts them again, and pushes to `builder_gc`, failing when it falls short.
    No host runs a Hercules agent outside it; gaea keeps the agents' vars and hands them to the VM.
    On gaea the VM gets only idle CPU, from its own top-level `builder.slice`.
    On the host, nix-daemon is capped, and the kubelet reserves its ceiling and the VMs' memory, since gaea has no swap.
  - `vm-host/` - What gaea does for each microVM: a tap with its `/30`, the logical volume's ownership, a mangle filter on what the VM may open (`vmHost.vms.<name>.filter`), and its secrets, which cloud-hypervisor cannot take as credentials, built into an erofs image attached as a read-only disk.
  - `pihole/` - Pi-hole on pik8s1, pik8s2 and pik8s6, outside rosequartz, so the LAN keeps a filtering resolver while the cluster is down.
    Its config is read-only NixOS, so external-dns cannot write `thecluster.lan` records into it the way it does for the in-cluster piholes; the whole zone is a wildcard to the rosequartz gateway (`pihole.gatewayAddress`) instead.
    The web UI password is the shared `pihole-admin` var.
    Machines still resolve through the in-cluster piholes until `modules/dns` points at these.
  - `ssh/` - System-level SSH behavior (currently just `ssh.inhibitSleepOnSsh`, a PAM hook that blocks suspend while an SSH session is open).
    SSH *client* config for erik lives in the dotfiles repo's `modules/ssh`.
  - `unifi/` - UniFi network module
  - `service/` - Clan service modules (`base`, `build-host`, `hercules-ci-agent`, `k3s`, `pi`, `trouble`); the rosequartz cluster's services come from the `cairn` input.
    The `build-host` service makes the Pis build on gaea (aarch64 under binfmt), with a gaea root key the Pis trust, so `clan machines update pik8sN` never compiles on a Pi.
    Deploy gaea before the Pis whenever its substituters or binfmt change.
    The `pi` service also trims the Pis to a minimal OS (`modules/service/pi/minimal.nix`): no linux-firmware, installer tools or docs, plus a debugging toolset for erik.
- Machine metadata lives in the [hosts](https://github.com/UnstoppableMango/hosts) flake's `hosts` output, consumed here and by dotfiles (which follows the same input), so the `internet` clan service and erik's ssh client config never drift apart.
  Each entry is a record (`ip`, `arch`, `tags`).
  Tags are **not** defined in this repo: edit them in the hosts flake and `nix flake update hosts`.
  Every host carries exactly one role tag (`control-plane`, `worker`, `workstation`), and the flake validates that.
- `clan.nix` owns only clan *membership*, as the `clanMachines` attrset of names.
  The hosts flake covers machines this clan does not manage, so `clanMachines` narrows it via `builtins.intersectAttrs`; the resulting `managed` set feeds both `inventory.machines` (tags) and the `internet` instance (addresses).
  Comment an entry out to drop a machine.
  A name that is not in the hosts flake throws rather than being silently dropped.
- `NETWORK.md` - VLANs, subnets, switch chain, and per-host IP/VLAN assignments, plus the known gaps between configured and reachable addresses.
  Read it before deriving network facts from `machines/*/configuration.nix`, since the physical topology those IPs sit on is recorded nowhere else.
- Home directories on hades are standalone Home Manager installs from the dotfiles repo (`erik@hades`, `tz@hades`), not NixOS modules here.
  This repo owns the machine and the system accounts (the `erik` and `tz` users instances in `clan.nix`), and installs the `home-manager` CLI for tz so that account can bootstrap its home. tz is the work account: hades also gives it zsh as its shell, the 1Password app (tz is its polkit owner), and Tailscale with tz as operator and shields up (no inbound tailnet connections, since the firewall is off), which joins the work tailnet only once tz runs `tailscale up`.
  - The rosequartz kubeconfig and its admin identity live in dotfiles' `hosts/hades.nix` and `modules/kubernetes/rosequartz`.
  - The apiserver VIP `10.0.69.100` is deliberately *not* in the `hosts` flake: it is not a machine, and it is already the default of `dotfiles.kubernetes.rosequartz.server`.
- `clan.nix` - Clan meta-config: cluster name/domain, machine inventory + tags, service instances, per-machine `imports`/overrides
- `vars/` - Clan-generated vars, split into `per-machine/` and `shared/` (SSH keys, password hashes, PKI, state versions)
- `sops/` - SOPS secrets and age keys
- `scripts/` - Utility scripts

### Key Flake Inputs

- `nixpkgs` (nixos-26.11) - The package set of every machine, workstations included, since clan has one for the whole clan (`docs/adr/0001-stable-nixpkgs-clan-wide.md`).
  `clan-core`, `cairn`, `mynix` and `dotfiles` follow it.
- `nixpkgs-unstable` (nixos-unstable) - Reaches a machine only as `pkgs.unstable.<name>`, through the overlay in `modules/unstable`, which the `base` instance attaches.
  Each use carries a comment saying why the machine's own nixpkgs won't do, and no top-level name is ever replaced with an unstable one.
- `flake-parts` - Modular flake framework
- `home-manager` - Not imported by any machine; it exists so `dotfiles` can follow it.
- `dotfiles` - Personal dotfiles flake; hades takes its `overlays.default`.
- `hercules-ci-agent` - Provides `nixosModules.multi-agent-service`, which `clan.nix` imports into the builder VM on gaea to run one agent per Hercules CI account.
  Its nixpkgs is not followed, so the agent package matches what upstream caches.
- `nixvirt` - NixVirt, only its `lib`, to write the gaming VM's libvirt domain XML.
- `microvm` - microvm.nix, for the VMs on gaea (`modules/attic`).
  Its `spectrum` input is only for the graphics hypervisor, so nothing fetches it.
- `kodi-themes` - Kodi skins from Gitea ([kodi/themes](https://gitea.thecluster.io/kodi/themes)); `clan.nix` adds Radeon Neon to `kodi.extraAddons` on agreus and vrk8s1.
  Kodi leaves a new system add-on disabled, so the skin is enabled and picked once per account in Kodi's UI.
- `hosts` - Machine inventory (name, ip, arch, role) shared with dotfiles, which follows this input
- `disko` - Declarative disk partitioning (each host has a `disk-config.nix`)
- `nixos-hardware` - Hardware-specific module presets (hades)
- `nixos-raspberrypi` - Raspberry Pi kernel, firmware, `config.txt` and the `kernel` bootloader for pik8s1-9, via `modules/service/pi/4b.nix`.
  It keeps its own pinned nixpkgs rather than following ours, so the kernel comes prebuilt from nixos-raspberrypi.cachix.org (a substituter on gaea and the Pis via `modules/cache/raspberrypi.nix`); `4b.nix` adds the two kernel attributes our 26.11 NixOS reads that its 26.05 kernel lacks.
- `clan-core` (26.05, following `nixpkgs`) - Clan cluster management framework; manages all machines via `clan.nix`
- `sops-nix` - SOPS secrets management; followed by both `clan-core` and `dotfiles`
- `nixos-facter` - Hardware detection for facter-based configs
- `nixos-anywhere` - Remote NixOS deployment
- `nixvim` - Neovim configuration (also pulled through `dotfiles`)
- `mynix` - Personal Nix utilities flake ([UnstoppableMango/nix](https://github.com/UnstoppableMango/nix)); its `flakeModules.ci` sets `herculesCI`
- `gomod2nix` - Go module packaging (used by `mynix`)
- `cairn` (26.05 clan-core, followed) - Kubernetes distribution on Nix and clan; provides every clan service the `rosequartz` cluster runs on.
  Pulls `a2b` (renders Flux manifests via the real `flux` CLI) and `inoculant` (addon-manifest bootstrap) in as its own inputs.
- `treefmt-nix` - Formatter config (nixfmt enabled)

### Formatter

`nix fmt` uses `treefmt` with only `nixfmt` enabled.

## Code Style

- Use `inputs@{ ... }` pattern when binding flake inputs
- Only `flake.nix`, `clan.nix` and clan services (`modules/service/`, through `importApply`) take `inputs`.
  Any other module takes the specific values it needs, such as `modules/gaming-vm`'s `nixvirt`, so it does not depend on the shape of this flake's inputs.
  Machines get no `inputs` in `specialArgs`.
- Use `with inputs; [ ... ]` when referencing multiple inputs in a module list
- Modules are plain NixOS modules; compose them into host configs via direct `imports`
- Each functional area under `modules/` gets its own directory with a `default.nix`

## Hosts

| Host          | Hardware              | Notes                                                     |
| ------------- | --------------------- | ---------------------------------------------------------- |
| hades         | ASUS ROG Strix X570-E | Primary desktop; AMD GPU; BTRFS; clan-managed |
| agreus        | Generic x86_64        | Office mini PC; clan-managed; facter hardware config; rosequartz worker; HTPC (Kodi, always on) |
| pollux        | Sandy Bridge i5, legacy BIOS | Basement rack server; clan-managed; facter hardware config; rosequartz worker |
| castor        | Sandy Bridge i5-2500  | Basement rack server; pollux's twin; rosequartz worker; firmware mode unverified, so it takes pollux's dual-mode grub |
| zeus          | Dual Xeon E5-2670 tower, legacy BIOS | Basement tower; clan-managed; rosequartz worker; BIOS-only grub, since its firmware's UEFI boot path crashes |
| gaea          | EPYC 7502 rack box, UEFI | Basement rack server; clan-managed; rosequartz worker; systemd-boot |
| apollo        | ASUS board, firmware mode unverified | Basement server; clan-managed; rosequartz worker; takes castor's dual-mode grub |
| vrk8s1        | GIGABYTE B550I AORUS PRO AX, Ryzen 7 5700G, RTX 2080 Ti | Living-room tower; clan-managed; rosequartz GPU worker; systemd-boot; Plasma Bigscreen on the Samsung Q90C as `tv` (`modules/bigscreen`), with Bluetooth for a DualShock 4, and Kodi (`modules/kodi`) and Steam (`modules/steam`) on the home screen |
| pik8s1–9      | Raspberry Pi 4B       | k8s cluster nodes; clan-managed; aarch64; pik8s7–9 (8GB) are the rosequartz control plane and pik8s4–5 (4GB) are etcd-only members (five etcd members in all); pik8s3 has left rosequartz and runs the Gatus uptime checker (`modules/uptime`), shown on its display; pik8s1, pik8s2 and pik8s6 have left rosequartz and run Pi-hole (`modules/pihole`) |

## Sub-Agent Guidance

Read additional AGENTS.md files when working in these areas:

- **Clan services** (`modules/service/`): read `./modules/service/AGENTS.md`
- **Rosequartz / Kubernetes**: the services live in the `cairn` input, not this repo.
  Read cairn's `AGENTS.md`, `docs/ARCHITECTURE.md`, and `modules/service/AGENTS.md`, plus the `rosequartz-*` instances in `clan.nix`.

## CI

Hercules CI builds `herculesCI` from `mynix.flakeModules.ci` (`flake.nix`): `onPush.default` builds the checks and packages of `x86_64-linux`, where each machine's toplevel is the package `<machine>-toplevel`, and `ci.nightly.packages` moves `installer-iso` to the 04:00 UTC nightly job.
The Pis' toplevels are `aarch64-linux` packages, which Hercules does not build.
`.github/workflows/ci.yml` calls `unmango/ci`'s `nix-ci.yml`, whose gate waits for Hercules, and its `required` job, the only check `main` requires, needs that call.
No job runs on the `thecluster` ARC runners.

## Agent skills

### Issue tracker

Issues are tracked in this repo's GitHub Issues.
See `docs/agents/issue-tracker.md`.

### Triage labels

The five default triage labels, each named after its role (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`).
See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `CONTEXT.md` and `docs/adr/` at the repo root.
See `docs/agents/domain.md`.
