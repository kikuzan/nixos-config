# Read the disk layout that the NixOS configuration records for nixosadm.
#
# The NixOS module of nixosadm writes the file when the system is built, so it
# always matches the configuration that built it.

const layout_path = "/etc/nixosadm/disk-layout.json"

def read []: nothing -> record {
  if not ($layout_path | path exists) {
    error make {
      msg: $"No disk layout file at '($layout_path)'.",
      help: "Rebuild this host with `modules.system.nixosadm` enabled, or pass --partition."
    }
  }

  open --raw $layout_path | from json --strict
}

# Report the device of the partition that the configuration mounts at the
# loader directory.
export def loader-device []: nothing -> string {
  let loader = read | get --optional loader

  if $loader == null {
    error make {
      msg: "The configuration records no partition for the loader.",
      help: "Pass --partition, for example --partition /dev/nvme0n1p1."
    }
  }

  $loader.device
}
