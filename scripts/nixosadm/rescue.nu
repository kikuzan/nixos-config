use ../lib/utils.nu run-as-root

const label_dir = "/dev/disk/by-partlabel"

# Report the partition labels that name a root partition: `root`, or a name
# ending in `-root`.
def root-labels []: nothing -> list<string> {
  if not ($label_dir | path exists) { return [] }

  ls --short-names $label_dir
  | each { $in.name }
  | where {|name| $name == "root" or ($name | str ends-with "-root") }
}

# Report the only partition labeled as a root.
def root-device []: nothing -> string {
  let labels = root-labels

  match ($labels | length) {
    0 => {
      error make {
        msg: "No partition is labeled 'root' or '*-root'.",
        help: "Pass --root with the root partition."
      }
    }
    1 => { $"($label_dir)/($labels.0)" }
    _ => {
      error make {
        msg: $"Several partitions could hold the root: ($labels | str join ', ').",
        help: $"Pass --root, for example --root ($label_dir)/($labels.0)."
      }
    }
  }
}

# Resolve a path as if the directory `root` were `/`, following every link.
#
# Links inside an installed system are absolute. Read from outside, they land on
# the running system's files instead, or on nothing. On NixOS even a single file
# such as /etc/fstab goes through three of them, into the store.
def resolve-in-root [root: string, path: string]: nothing -> string {
  mut pending = $path | path split | skip 1
  mut resolved = []
  mut hops = 0

  while ($pending | is-not-empty) {
    let name = $pending | first
    $pending = $pending | skip 1

    if $name == ".." {
      $resolved = $resolved | drop 1
    } else if $name != "." {
      let candidate = $resolved ++ [$name]
      let real = $"($root)/($candidate | str join '/')"

      if ($real | path type) == "symlink" {
        $hops += 1

        if $hops > 40 {
          error make { msg: $"Too many links while resolving '($path)' under '($root)'." }
        }

        let link = ^readlink $real | str trim
        let parts = $link | path split

        if ($link | str starts-with "/") {
          $resolved = []
          $pending = ($parts | skip 1) ++ $pending
        } else {
          $pending = $parts ++ $pending
        }
      } else {
        $resolved = $candidate
      }
    }
  }

  $"($root)/($resolved | str join '/')"
}

# Report the mount points of an fstab, apart from root and swap, with parents
# first.
def other-mount-points [fstab: string]: nothing -> list<string> {
  open --raw $fstab
  | lines
  | parse --regex '^\s*(?<device>[^#\s]\S*)\s+(?<mount_point>\S+)\s+(?<fs_type>\S+)'
  | where fs_type != "swap" and mount_point not-in ["/" "none"]
  | each { $in.mount_point }
  | sort-by { str length }
}

def is-mounted [directory: string]: nothing -> bool {
  (^findmnt --mountpoint $directory | complete | get exit_code) == 0
}

# Report the directories where a device is mounted. `findmnt` follows a link
# such as a partition label to the device.
def mounts-of [device: string]: nothing -> list<string> {
  let result = ^findmnt --noheadings --output TARGET --source $device | complete

  if $result.exit_code == 0 { $result.stdout | lines } else { [] }
}

# Refuse the root directory as a target. Mounting over it, or unmounting it,
# takes the running system down.
def check-target [target: string]: nothing -> nothing {
  if ($target | path expand) == "/" {
    error make {
      msg: "The target is the root directory of the running system.",
      help: "Use a directory such as /mnt."
    }
  }
}

# Mount an installed system under a directory, ready for `nixos-enter`.
#
# The root comes from a partition label. The other mounts come from the
# installed system's own fstab, so each keeps its configured options.
export def "main rescue mount" [
  --root: string # Partition holding the installed root. Defaults to the only partition labeled root or ending in -root.
  --subvol: string = "@" # Btrfs subvolume that holds the root.
  --target: string = "/mnt" # Directory to mount the installed system under.
] {
  check-target $target

  if (is-mounted $target) {
    error make {
      msg: $"Something is already mounted at '($target)'.",
      help: $"Run `nixosadm rescue unmount --target ($target)` first."
    }
  }

  let device = if $root == null { root-device } else { $root }
  let mounts = mounts-of $device

  if ($mounts | is-not-empty) {
    error make {
      msg: $"'($device)' is already mounted at '($mounts | first)'. This looks like a running system.",
      help: "Run this from the installer image, or pass --root to choose another partition."
    }
  }

  print $"mounting ($device) at ($target)"

  run-as-root mkdir --parents $target
  run-as-root mount --options $"subvol=($subvol)" $device $target

  let fstab = resolve-in-root $target "/etc/fstab"

  if not ($fstab | path exists) {
    error make {
      msg: $"No /etc/fstab under '($target)', so '($device)' holds no NixOS system.",
      help: $"Run `nixosadm rescue unmount --target ($target)`, then pass --root or --subvol."
    }
  }

  for mount_point in (other-mount-points $fstab) {
    run-as-root mount --fstab $fstab --target-prefix $target $mount_point
  }

  print $"mounted. Enter it with `nixos-enter --root ($target)`."
}

# Unmount everything that `rescue mount` mounted under a directory.
export def "main rescue unmount" [
  --target: string = "/mnt" # Directory the installed system is mounted under.
] {
  check-target $target

  if not (is-mounted $target) {
    error make {
      msg: $"Nothing is mounted at '($target)'.",
      help: "Run `nixosadm rescue mount` first."
    }
  }

  run-as-root umount --recursive $target

  print $"unmounted ($target)."
}
