# Report every partition, carrying the path of the disk that holds it.
#
# The nested form is what carries the disk, since `--list` flattens it and
# names the disk by kernel name alone.
def partitions []: nothing -> table {
  ^lsblk --json --output NAME,PARTN,PARTTYPE,PARTLABEL,FSTYPE,LABEL,MOUNTPOINTS,PATH
  | from json --strict
  | get blockdevices
  | each {|disk|
    $disk.children?
    | default []
    | insert disk_path $disk.path
  }
  | flatten
  | rename --column {
    partn: number,
    parttype: type,
    partlabel: label,
    fstype: fs_type,
    label: fs_label,
    mountpoints: mount_points
  }
}

# Report the disk that holds a partition, and the number of the partition.
# Any path to the partition works, including a `by-partlabel` link.
#
# The kernel states both in sysfs, which `nixos-enter` mounts. `lsblk` shows no
# partition type or label there.
export def partition-of [device: string]: nothing -> record<disk_path: string, number: int> {
  let node = $device | path expand
  let entry = $"/sys/class/block/($node | path basename)"

  if not ($node | path exists) {
    error make {
      msg: $"No device at '($device)'. The disk may not be attached.",
      help: "Run `nixosadm disk list` to see the partitions."
    }
  }

  if not ($"($entry)/partition" | path exists) {
    error make {
      msg: $"'($node)' is a whole disk or another device, not a partition.",
      help: "Run `nixosadm disk list` to see the partitions."
    }
  }

  {
    disk_path: $"/dev/($entry | path expand | path dirname | path basename)",
    number: (open --raw $"($entry)/partition" | str trim | into int)
  }
}

# Report the system partitions.
export def "main disk list" [] {
  partitions
}

# The type a GPT partition table gives an EFI system partition.
const esp_partition_type = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"

# Report the EFI system partitions.
export def "main disk esp" [] {
  partitions | where ($it.type | default "" | str lowercase) == $esp_partition_type
}
