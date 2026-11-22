{
  flake.modules.homeManager.programming-phoenix =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [ inotify-tools ];
    };
}
