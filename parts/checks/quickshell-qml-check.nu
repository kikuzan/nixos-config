# Lint the QML sources of the bar.
#
# The sources hold Nix template placeholders, which are not valid QML, so the
# check works on a writable copy where each placeholder carries a value of the
# right type. The copy also needs the qmldir files that the Nix module
# generates, because a singleton is only resolvable through one.

const lint_tree = "tree"

const type_info_tree = "type-info"

# A component block of a type information file, as a split boundary.
const component_separator = "    Component {"

# Report the names a module registers, which is what a stub can shadow. A
# registered type carries an `exports` entry and a stub never does.
def registered-types [files: list<path>]: nothing -> list<string> {
  $files
  | each {|file|
    open --raw $file
    | split row $component_separator
    | where ($it | str contains "exports:")
    | each {|block| $block | parse --regex 'name: "(?<name>[^"]+)"' | get name.0? }
  }
  | flatten
  | compact
  | uniq
}

# Report the type information of Quickshell without the stubs that hide a
# better answer.
#
# Qt 6.12 records a type that a module references but does not register as an
# opaque stub, and the stub shadows whatever the name would otherwise resolve
# to, leaving it without members. A read of `margins.top`, of
# `ObjectModel.values`, or of the length of a notification's actions is then
# reported as missing.
#
# Only two kinds of stub are dropped. One names a type another module
# registers, which is the definition the stub hides. The other names a
# `QList` of pointers, which resolves as a list, and so carries a length,
# when nothing shadows it. The rest name foreign C++ types that resolve to
# nothing either way, so the stub is all the information there is.
def prepare-type-info [quickshell_qml_dir: path]: nothing -> nothing {
  cp --recursive $quickshell_qml_dir $type_info_tree
  ^chmod --recursive +w $type_info_tree

  let files = glob $"($type_info_tree)/**/*.qmltypes" --no-dir
  let registered = registered-types $files

  for file in $files {
    let original = open --raw $file

    let shadowing = $original
      | split row $component_separator
      | where ($it | str contains "isTypeOpaque: true")
      | each {|block| $block | parse --regex 'name: "(?<name>[^"]+)"' | get name.0? }
      | compact
      | where {|name| $name in $registered or ($name | str starts-with "QList<") }

    let stripped = $shadowing | reduce --fold $original {|name, text|
      # A name holds regular-expression metacharacters, `QList<T*>` among them.
      let quoted = $name | str replace --all --regex '([\\^$.|?*+()\[\]{}])' '\${1}'

      let one_line = '(?m)^[ \t]*Component \{ isTypeOpaque: true; name: "' + $quoted + '";[^\n]*\}\n'

      let block = '(?m)^[ \t]*Component \{\n[ \t]*isTypeOpaque: true\n([ \t]*\w+: [^\n]*\n)*?[ \t]*name: "' + $quoted + '"\n([ \t]*\w+: [^\n]*\n)*?[ \t]*\}\n'

      $text
      | str replace --all --regex $one_line ''
      | str replace --all --regex $block ''
    }

    if $stripped != $original {
      $stripped | save --force $file
    }
  }
}

def prepare-source-tree [source_dir: path]: nothing -> nothing {
  cp --recursive $source_dir $lint_tree
  ^chmod --recursive +w $lint_tree
}

def replace-template-values []: nothing -> nothing {
  let config = [$lint_tree config Config.qml] | path join

  open --raw $config
  | str replace --all "@fontFamily@" "sans-serif"
  | str replace --all "@fontFamilyMono@" "monospace"
  | str replace --all "@fontSizeBase@" "10"
  | str replace --all "@whereAmI@" "/bin/true"
  | save --force $config

  let theme = [$lint_tree config Theme.qml] | path join

  open --raw $theme
  | str replace --all --regex '@base[0-9A-F]{2}@' "#000000"
  | save --force $theme
}

# A qmldir lists every type in its directory, and only a directory holding a
# singleton needs one.
def write-qmldirs []: nothing -> nothing {
  glob $"($lint_tree)/**/*.qml" --no-dir
  | group-by {|file| $file | path dirname }
  | items {|directory, files|
    let types = $files | each {|file| {
      name: ($file | path basename | str replace ".qml" "")
      singleton: (open --raw $file | str contains "pragma Singleton")
    } }

    if ($types | any {|type| $type.singleton }) {
      $types
      | each {|type|
        if $type.singleton {
          $"singleton ($type.name) 1.0 ($type.name).qml"
        } else {
          $"($type.name) 1.0 ($type.name).qml"
        }
      }
      | str join (char newline)
      | save --force ([$directory qmldir] | path join)
    }
  }
  | ignore
}

def main [source_dir: path, quickshell_qml_dir: path, qt_qml_dir: path] {
  prepare-type-info $quickshell_qml_dir
  prepare-source-tree $source_dir
  replace-template-values
  write-qmldirs

  let qml_files = glob $"($lint_tree)/**/*.qml" --no-dir

  # qmllint reads a qmldir only when it is named, so a singleton is otherwise
  # reported as undeclared although its qmldir declares it.
  let qmldirs = glob $"($lint_tree)/**/qmldir" --no-dir | each {|file| ["-i" $file] } | flatten

  ^qmllint ...$qmldirs -I $type_info_tree -I $qt_qml_dir -I $lint_tree ...$qml_files
}
