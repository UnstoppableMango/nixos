# B8 is not protocol-compatible with B7, so Windows must run the B8-rc1 IDD too.
{
  looking-glass-client,
  elfutils,
  fuse3,
  libdecor,
  libunwind,
  usbredir,
}:
looking-glass-client.overrideAttrs (prev: {
  version = "B8-rc1";
  src = prev.src.override {
    rev = "B8-rc1";
    hash = "sha256-ropEJC9+Gg85DS9XRuTb2IRGNNmUcA09Sy/cN6DTvZE=";
  };
  # The vendored nanosvg is what B8 builds against; nixpkgs' unvendor patch no longer applies.
  patches = [ ];
  buildInputs = prev.buildInputs ++ [
    elfutils
    fuse3
    libdecor
    libunwind
    usbredir
  ];
})
