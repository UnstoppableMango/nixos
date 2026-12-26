# The whole clan runs stable nixpkgs

Every clan machine, workstations included, is built from one stable nixpkgs, `nixos-26.11`.
An unstable package reaches a machine only as `pkgs.unstable.<name>`, through the overlay in `modules/unstable`.

On nixos-unstable, each weekly lock bump changed every toplevel: every machine redeployed, some rebooted, and Hercules rebuilt them all.
The Pis were hit hardest, since whatever cache.nixos.org lacked for aarch64 was compiled under emulation on gaea at deploy time.
Stable bumps are backports that are mostly cached already, so a bump leaves most toplevels alone.

Workstations go with the servers because clan uses [one package set for all machines](https://clan.lol/docs/26.05/reference/options/clan) and offers only a per-architecture `pkgsForSystem`.
Putting hades back on unstable would mean taking it out of the clan or moving the servers with it.

## Consequences

- `clan-core`, `cairn`, `mynix` and `dotfiles` follow the one `nixpkgs` input, so the lock holds a single nixpkgs for machines, plus `nixpkgs-unstable`.
- Each `pkgs.unstable` use carries a comment saying why stable won't do, and a TODO when it can go.
  The overlay never replaces a top-level name, since that would rebuild everything depending on it against unstable.
- Desktop software on hades and theia comes from home-manager in the dotfiles repo, which keeps its own nixpkgs, so a stable system doesn't age the apps used daily.
- cairn keeps its own `nixpkgs` on unstable and runs its VM test on `nixos-26.11` as well, so a module that drifts between branches fails there first.
- Moving to the next release is a deliberate change of the input's `ref`.
  A stateful package that would go backwards at such a move is pinned through `pkgs.unstable` until stable catches up.
- Lock maintenance stays weekly for both inputs, so security backports keep arriving.

## Rejected

- **Stable servers, unstable workstations.** Clan has no per-machine package set.
- **An overlay that swaps chosen top-level packages for unstable ones.** One swapped library rebuilds its dependents outside the cache, which is the cost this decision removes.
- **Staying on unstable and bumping the lock less often.** Each bump would still rebuild every machine, and security fixes would arrive late.
