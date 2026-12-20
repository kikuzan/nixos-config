# Administration commands for this system.
#
# Needs these programs on PATH: sudo, lsblk, efibootmgr, stat, readlink, mkdir,
# mount, umount, findmnt.

use ../lib/utils.nu [is-in-chroot print-help]

use disk.nu [
  "main disk list"
  "main disk esp"
]

use boot.nu [
  "main boot list"
  "main boot create"
  "main boot delete"
  "main boot order"
  "main boot reorder"
  "main boot next"
]

use rescue.nu [
  "main rescue mount"
  "main rescue unmount"
]

const script_name = path self | path basename

# Refuse the escalation, not the user. An installer logs in as root and has no
# other account, so `is-admin` here would lock out the install it is for.
#
# `sudo nixos-enter` leaves the variable set inside the chroot, where we already
# run as root.
if ($env.SUDO_USER? | is-not-empty) and not (is-in-chroot) {
  error make $"Don't run ($script_name) with sudo. It will escalate its privileges when needed."
}

# Report the disks of this system.
def "main disk" [] {
  print-help $script_name disk
}

# Read or change the firmware boot entries.
def "main boot" [] {
  print-help $script_name boot
}

# Mount an installed system to repair it from the installer image.
def "main rescue" [] {
  print-help $script_name rescue
}

# Administer this system.
def main [] {
  print-help $script_name
}
