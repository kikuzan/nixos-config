{
  description = "NixOS configuration flake";

  outputs =
    { self, ... }:
    let
      pins = import ./.tack { };

      flake = self // {
        inputs = pins;
      };

      inputs = pins // {
        self = flake;
      };
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ (inputs.import-tree ./parts) ];
    };
}
