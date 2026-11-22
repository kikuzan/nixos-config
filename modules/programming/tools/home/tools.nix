{
  flake.modules.homeManager.programming-tools =
    {
      osConfig,
      pkgs,
      ...
    }:
    {
      home.packages = with pkgs; [
        devenv
        git-lfs
      ];

      programs.direnv = {
        enable = true;
        nix-direnv.enable = osConfig.modules.features.programming-nix or false;
      };
    };
}
