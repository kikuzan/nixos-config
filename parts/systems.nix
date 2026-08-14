{ inputs, ... }:

{
  systems = import inputs.systems;

  perSystem =
    { inputs', ... }:
    {
      _module.args = {
        pkgs = inputs'.nixpkgs.legacyPackages;

        # The Nushell writers that report a parse error at build time. Only that
        # overlay is applied, so a check does not rebuild everything the system
        # overlays touch.
        nuPkgs = inputs'.nixpkgs.legacyPackages.extend (import ../overlays/nu-writers.nix);
      };
    };
}
