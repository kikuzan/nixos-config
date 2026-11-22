{ inputs, config, ... }:

let
  inherit (inputs) nixpkgs;
  inherit (nixpkgs) lib;

  system = "x86_64-linux";
  libs = import ../lib { inherit (nixpkgs) lib; } // {
    inherit features;
  };
  overlays = import ../overlays { inherit inputs system libs; };

  builder = import ../lib/builder.nix {
    inherit (nixpkgs) lib;
    inherit libs;
  };

  # The groups that hosts opt in to by importing a feature. The other groups
  # still load for every host.
  optInGroups = [ "programming" ];

  isOptIn =
    name: lib.any (group: lib.hasPrefix "${group}-" name && name != "${group}-options") optInGroups;

  loaded =
    class: lib.attrValues (lib.filterAttrs (name: _: !isOptIn name) config.flake.modules.${class});

  # A feature is the NixOS and Home Manager modules that share one name. The key
  # lets a profile and a role import it twice, and lets a host disable it.
  features =
    let
      inherit (config.flake) modules;
    in
    name: {
      key = "feature/${name}";

      imports = [
        { modules.features.${name} = true; }
      ]
      ++ lib.optional (modules.nixos ? ${name}) modules.nixos.${name}
      ++ lib.optional (modules.homeManager ? ${name}) (
        { machine, ... }:
        lib.optionalAttrs machine.homeManager {
          home-manager.sharedModules = [
            {
              key = "feature/home/${name}";
              imports = [ modules.homeManager.${name} ];
            }
          ];
        }
      );
    };

  mkUser = username: {
    inherit username;
    name = "Muhammad H. Fauzan";
    gitEmail = "14904191+chouzan@users.noreply.github.com";
  };

  user = mkUser "chouzan";

  mkMachine = builder.mkMachineDefaults { inherit inputs system user; };

  # TODO: Extend `nixosadm` beyond firmware boot entries
  # - Similar to `eos` from EndeavourOS
  # - Commit hardware-configuration.nix and stateVersion changes after install
  # - System maintenance, updates, garbage collection
  # - Explore integration with nh (github:nix-community/nh) for better UX
  machines = {
    panthera = mkMachine { };
    neofelis = mkMachine { };
    acinonyx = mkMachine { user = mkUser "muhifauzan"; };

    leopardus = mkMachine {
      homeManager = false;
      aliases = [ "installer" ];
    };

    otocolobus = mkMachine {
      aliases = [ "wsl" ];
    };
  };

  extraModules =
    with inputs;
    [
      sops-nix.nixosModules.sops
      nix-index-database.nixosModules.default
      quadlet-nix.nixosModules.quadlet
      disko.nixosModules.disko
      stylix.nixosModules.stylix
    ]
    ++ loaded "nixos";

  extraHomeManagerModules =
    with inputs;
    [
      sops-nix.homeManagerModules.sops
      quadlet-nix.homeManagerModules.quadlet
    ]
    ++ loaded "homeManager";
in
{
  flake.nixosConfigurations =
    builder.buildConfigurations machines extraModules extraHomeManagerModules
      overlays;
}
