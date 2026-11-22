{
  flake.modules.nixos.nix-ld =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      inherit (config.modules) features;

      langLdLibs = {
        python = pkgs.python3;
      };

      activeLdLibs = lib.foldlAttrs (
        acc: lang: pkgs:
        acc ++ lib.flatten (lib.optionals (features."programming-${lang}" or false) pkgs)
      ) [ ] langLdLibs;

      ldRequired = activeLdLibs != [ ];
    in
    {
      config.programs.nix-ld = lib.mkIf ldRequired {
        enable = true;
        libraries = activeLdLibs;
      };
    };
}
