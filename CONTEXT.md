# THECLUSTER machines

The NixOS machines in Erik's basement and around the house, and what runs on them.

## Gaming VM

**Gaming VM**:
A Windows guest on a desktop host that games run in, with a GPU of its own and its picture shown on the host through Looking Glass.
_Avoid_: Windows VM, passthrough VM

**Guest GPU**:
The GPU a gaming VM owns, bound to vfio-pci from boot so no host driver ever touches it.
_Avoid_: passthrough GPU, dGPU

**Host GPU**:
The GPU the host's own desktop runs on, next to the guest GPU.
_Avoid_: iGPU, primary GPU

## Distro

**Distro**:
A desktop NixOS setup kept in this repo for a machine outside the clan, which its owner's own flake imports alongside that machine's hardware and account.
Changes reach the machine when its owner updates their flake, and the owner takes over pieces of it as they choose.
_Avoid_: profile, preset

**Eject**:
To drop part of the distro from a machine's own flake and own that part there instead.
