{
  flake.modules.homeManager.programming-node =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [ nodejs ];
      programs.bun.enable = true;
    };
}
