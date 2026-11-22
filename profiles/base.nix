{ libs, ... }:

let
  inherit (libs) features utils;
in
{
  imports = [ (features "programming-nix") ];

  modules = {
    system.dns.encrypted.enable = utils.mkProfileDefault true;
    system.nixosadm.enable = utils.mkProfileDefault true;
    nix.nix-index-database.enable = utils.mkProfileDefault true;
    packages.admin.enable = utils.mkProfileDefault true;

    programs = {
      zsh.enable = utils.mkProfileDefault true;
      nushell.enable = utils.mkProfileDefault true;
      vim.enable = utils.mkProfileDefault true;
      zoxide.enable = utils.mkProfileDefault true;
      carapace.enable = utils.mkProfileDefault true;
    };
  };
}
