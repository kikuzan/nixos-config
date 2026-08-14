_:

{
  perSystem =
    { pkgs, nuPkgs, ... }:
    let
      inherit (pkgs) lib;

      flakeSrc = ../..;

      nixSource = lib.fileset.toSource {
        root = flakeSrc;

        # tack writes .tack/default.nix and rewrites it on an update, so the
        # static check leaves it alone.
        fileset = lib.fileset.unions [
          (lib.fileset.difference (lib.fileset.fileFilter (file: file.hasExt "nix") flakeSrc) (
            flakeSrc + "/.tack"
          ))
          (flakeSrc + "/statix.toml")
        ];
      };

      nixStaticCheck = nuPkgs.writeNuBinChecked "nix-static-check" { } ./nix-static-check.nu;
    in
    {
      checks.nix-static =
        pkgs.runCommandLocal "nix-static-check"
          {
            nativeBuildInputs = with pkgs; [
              nixf
              statix
              deadnix
            ];
          }
          ''
            ${lib.getExe nixStaticCheck} ${nixSource}
            touch "$out"
          '';
    };
}
