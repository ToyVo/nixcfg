let
  inputs = (import ../../../.tack) { };
  homelab = import ../../../homelab.nix;
  stablePkgs = import inputs.nixos-stable {
    inherit system;
    config.allowUnfree = true;
  };
  system = "aarch64-darwin";
  unstablePkgs = import inputs.nixos-unstable {
    inherit system;
    config.allowUnfree = true;
  };
in
inputs.nix-darwin.lib.darwinSystem {
  # Temporary replacement while FQ-M-907WN2P9 is being repaired -
  # intentionally shares the same configuration.
  modules = [ ../FQ-M-907WN2P9/configuration.nix ];
  pkgs = unstablePkgs;
  specialArgs = {
    inherit
      homelab
      inputs
      stablePkgs
      system
      unstablePkgs
      ;
  };
}
