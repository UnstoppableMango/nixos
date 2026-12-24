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
