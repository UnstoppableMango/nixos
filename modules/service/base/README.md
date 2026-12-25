# Base

Plain NixOS modules that every clan machine carries, attached through the `base` instance's `tags.all` role in `clan.nix` so a new machine inherits them without editing its `configuration.nix`.

- [disk-push](../../disk-push/default.nix): pushes free space on `/` to Gatus at `uptimeUrl` over pinned TLS every five minutes, failing under 10% free
- [dns](../../dns/default.nix): the clan-wide resolvers and the `~thecluster.lan` routing domain
- [gc](../../gc/default.nix): weekly `nh clean`, run with the agents stopped on Hercules CI agent machines
- [nix](../../nix/default.nix): daemon settings that are not about where it fetches from
- [pki](../../pki/default.nix): trust in the UnMango Root CA G2, which `*.thecluster.lan` chains to
- [unstable](../../unstable/default.nix): `pkgs.unstable`, the one way an unstable package reaches a machine

The service also installs `smartmontools`, for reading drive health with `smartctl`, and sets the time zone to `America/Chicago`.
Without one, `/etc/localtime` is missing, so Qt and Chromium apps (Plasma, Kodi, Steam) see `Etc/Unknown` and timers such as `04:00` fire in UTC.

Substituters and trusted keys are attached separately, by the `clan-cache` instance.
