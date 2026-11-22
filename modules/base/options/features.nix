{
  flake.modules.nixos.base-options =
    { lib, ... }:
    {
      options.modules.features = lib.mkOption {
        type = lib.types.attrsOf lib.types.bool;
        default = { };

        description = ''
          The opt-in features that the host imports. Every imported feature sets
          its own name to true, so a module can read whether a feature is on.
        '';
      };
    };
}
