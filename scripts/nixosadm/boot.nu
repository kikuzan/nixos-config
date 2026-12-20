use ../lib/from-parsers.nu [
  "from efibootmgr entries"
  "from efibootmgr order"
]

use ../lib/utils.nu run-as-root
use disk.nu
use disk-layout.nu

const hostname_file = "/etc/hostname"

def entries []: nothing -> table {
  ^efibootmgr | from efibootmgr entries
}

# A number names an entry only while that entry exists. Creating one takes the
# lowest free number, so a deleted number later names something else.
def find-entry [id: string, known: table]: nothing -> record {
  if not ($id =~ '^[0-9A-Fa-f]{4}$') {
    error make {
      msg: $"'($id)' is not a boot entry number.",
      help: "Run `nixosadm boot list` to see the boot entries."
    }
  }

  let matches = $known | where id == ($id | str uppercase)

  if ($matches | is-empty) {
    error make {
      msg: $"No boot entry numbered '($id)'.",
      help: "Run `nixosadm boot list` to see the boot entries."
    }
  }

  $matches | first
}

# List the firmware boot entries.
export def "main boot list" [] {
  entries
}

# Report the name of the machine whose files these are.
#
# Inside a chroot the kernel still reports the name of the system outside it,
# such as the installer image's. The name that the chroot's own configuration
# sets is in /etc/hostname.
def hostname []: nothing -> string {
  let configured = if ($hostname_file | path exists) {
    open --raw $hostname_file | str trim
  } else {
    ""
  }

  if ($configured | is-empty) { sys host | get hostname } else { $configured }
}

# Name the boot entry: the label, then the host in parentheses.
#
# The host defaults to the machine whose files these are. An empty host appends
# nothing.
def entry-label [label: string, host: any]: nothing -> string {
  if ($label | is-empty) {
    error make {
      msg: "No boot entry name given.",
      help: "Pass --label, or leave it at its default."
    }
  }

  let host = if $host == null { hostname } else { $host }

  if ($host | is-empty) { $label } else { $"($label) \(($host)\)" }
}

# Create a firmware boot entry for the loader this system installs.
#
# NixOS writes the loader but never the entry, because installing at the
# fallback path forbids writing firmware variables. The entry outlives every
# rebuild, and is lost if firmware forgets its variables.
export def "main boot create" [
  --label: string = "NixOS" # Name to show in the firmware boot menu.
  --host: string # Name appended to the label. Defaults to the machine whose files these are. Pass an empty name to append nothing.
  --loader: string = '\EFI\NixOS\grubx64.efi' # Loader path within the partition.
  --partition: string # EFI system partition holding the loader. Defaults to the partition that the configuration mounts at the loader directory.
] {
  let label = entry-label $label $host
  let existing = entries | where label == $label

  if ($existing | is-not-empty) {
    error make {
      msg: $"A boot entry named '($label)' exists as Boot($existing.id.0).",
      help: $"Delete it first with `nixosadm boot delete ($existing.id.0)`."
    }
  }

  let device = if $partition == null { disk-layout loader-device } else { $partition }

  # efibootmgr takes a disk and a partition number, not a partition device.
  let loader_partition = disk partition-of $device

  print $"creating '($label)' for ($loader_partition.disk_path) partition ($loader_partition.number): ($loader)"

  run-as-root efibootmgr --create --disk $loader_partition.disk_path --part $loader_partition.number --label $label --loader $loader

  print $"entry created. Run `nixosadm boot list` for its number, then move it with `nixosadm boot reorder`, or in the firmware setup where a written order does not survive a reboot."
}

# Delete a firmware boot entry.
export def "main boot delete" [id: string] {
  let entry = find-entry $id (entries)

  run-as-root efibootmgr --bootnum $entry.id --delete-bootnum

  print $"deleted Boot($entry.id) '($entry.label)'."
}

# Pair each number in the boot order with the entry that it names.
#
# Firmware may leave a number in the order after deleting its entry, so a number
# without an entry stays in the table, marked as missing.
def order-entries []: string -> table<id: string, active: bool, label: string, device_path: string> {
  let output = $in

  $output
  | from efibootmgr order
  | wrap id
  | join --left ($output | from efibootmgr entries) id
  | default false active
  | default "(no such entry)" label
  | default "" device_path
}

# Report the boot order, with each entry as `boot list` shows it.
export def "main boot order" [] {
  ^efibootmgr | order-entries
}

# Move the numbered entries to the front of the boot order.
#
# The entries left out keep their order behind them.
#
# Firmware may keep its own order and rebuild this one at boot, discarding what
# is written here. Where that happens, set the order in the firmware setup.
export def "main boot reorder" [...ids: string] {
  if ($ids | is-empty) {
    error make {
      msg: "No boot entry number given.",
      help: "Run `nixosadm boot list` to see the boot entries."
    }
  }

  # One read answers both what exists and what the order is.
  let output = ^efibootmgr
  let known = $output | from efibootmgr entries

  # Check every number before writing. `each` would hide which one failed.
  for id in $ids { find-entry $id $known }

  # Firmware prints numbers in upper case; match it so a number already in the
  # order is recognised.
  let ids = $ids | each { $in | str uppercase } | uniq

  let order = $ids ++ ($output | from efibootmgr order | where $it not-in $ids)

  run-as-root efibootmgr --bootorder ($order | str join ",")

  print $"boot order: ($order | str join ", ")"
}

# Boot the numbered entry once, leaving the boot order alone.
export def "main boot next" [id: string] {
  let entry = find-entry $id (entries)

  run-as-root efibootmgr --bootnext $entry.id

  print $"next boot: Boot($entry.id) '($entry.label)'."
}
