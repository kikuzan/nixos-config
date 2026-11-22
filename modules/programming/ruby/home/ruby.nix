{
  flake.modules.homeManager.programming-ruby =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [ ruby ];
    };
}
