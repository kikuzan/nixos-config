{
  flake.modules.homeManager.programming-elixir =
    { pkgs, ... }:
    {
      home.packages = with pkgs.beamPackages; [
        elixir
        expert
      ];
    };
}
