{
  flake.modules.nixos.nix-options =
    { lib, ... }:

    {
      options.modules.nix.nix-index-database.enable = lib.mkEnableOption "nix-index database with comma";
    };
}
