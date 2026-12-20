# Print the help for one of the calling script's commands.
#
# Nushell names a script's commands after its file, so `--help` reports that
# name while `help main` reports `main`. Asking by the file name matches both.
#
# The caller passes the name, because `path self` here would report this file.
export def print-help [script_name: string, ...words: string]: nothing -> nothing {
  help ...[$script_name ...$words] | print
}

# Report the device and inode of a directory, or null where stat fails.
def directory-id [path: string]: nothing -> any {
  let result = ^stat --dereference --format '%d:%i' $path | complete

  if $result.exit_code == 0 { $result.stdout | str trim } else { null }
}

# Report whether this process runs inside a chroot, such as under `nixos-enter`.
#
# A chroot has a different root than process 1. Only root may inspect process 1,
# so other callers get false. A chroot on a bind mount of the same filesystem
# goes undetected.
export def is-in-chroot []: nothing -> bool {
  let outer = directory-id /proc/1/root/

  $outer != null and $outer != (directory-id /)
}

# Run a program as root, skipping sudo when already root.
#
# The program is passed by path, because sudo gives the command a different
# PATH. A Nushell built-in such as `mkdir` has no path, so only an external
# program with that name counts.
#
# Redirect the output rather than `ignore` it, which would swallow the exit
# status too. stderr stays open for the password prompt.
#
# `--wrapped` keeps the program's flags out of this command's own parsing.
export def --wrapped run-as-root [program: string, ...arguments: string]: nothing -> nothing {
  let resolved = which --all $program | where type == "external" | get --optional path.0

  if $resolved == null {
    error make {
      msg: $"No program named '($program)' is installed.",
      help: "Install it, or check that it is on PATH."
    }
  }

  if (is-admin) {
    ^$resolved ...$arguments o> /dev/null
  } else {
    ^sudo $resolved ...$arguments o> /dev/null
  }
}
