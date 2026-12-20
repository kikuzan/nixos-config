{
  flake.modules.nixos.system-nixosadm =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      inherit (config) modules;
      cfg = modules.system;
      loader_filesystem = config.fileSystems.${config.boot.loader.efi.efiSysMountPoint} or null;
    in
    {
      config = lib.mkIf cfg.nixosadm.enable {
        environment.systemPackages = [ pkgs.nixosadm ];

        # The partitions that are mounted cannot say which one holds the loader,
        # because a rescue may have mounted the wrong one. The configuration
        # knows, so nixosadm reads the partition from this file.
        #
        # The device is recorded as written, so it must be a device path such as
        # /dev/disk/by-partlabel/boot. A tag such as UUID=... is not supported.
        #
        # `loader` is null where nothing is mounted at the loader directory, as
        # on the installer image, or where that filesystem names no device.
        environment.etc."nixosadm/disk-layout.json".text = builtins.toJSON {
          loader =
            if loader_filesystem != null && loader_filesystem.device != null then
              { inherit (loader_filesystem) device; }
            else
              null;
        };
      };
    };
}
