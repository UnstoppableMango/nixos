# A distro for machines outside the clan

A coworker who is new to Nix runs a desktop NixOS machine that this clan does not manage.
Its desktop lives here as `nixosModules.distro`, and the machine's own flake holds only its hardware, hostname, account and locale.
The machine follows this repo's `main` and builds on this repo's nixpkgs, so the `distro` check in this repo's CI catches a break before the machine updates.

## Considered options

- The whole config in the machine's own flake, importing single modules from here.
  Rejected because every change made here would need a matching edit there, by someone who does not know Nix yet.
- A tagged release of this repo for the machine to follow.
  Rejected because nobody here cuts releases, and the check gives the same protection.

## Consequences

The owner takes over a part by turning off its `distro.<part>.enable` and writing that part in their flake ("ejecting").
A change to the distro reaches the machine on its next update with no review from its owner, so changes here keep the owner in mind.
