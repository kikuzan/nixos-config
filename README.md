# NixOS Configuration

[![NixOS Unstable](https://img.shields.io/badge/NixOS-unstable-4D6FB7.svg?style=flat&logo=nixos&logoColor=white)](https://nixos.org)
[![NixOS Flakes](https://img.shields.io/badge/NixOS-Flakes-4D6FB7.svg?style=flat&logo=nixos&logoColor=white)](https://wiki.nixos.org/wiki/Flakes)
[![Home Manager](https://img.shields.io/badge/Nix_Community-Home_Manager-4D6FB7.svg?style=flat&logo=nixos&logoColor=white)](https://github.com/nix-community/home-manager)

Personal NixOS configuration with an opinionated abstraction layer over NixOS and Home Manager. **This is a reference implementation** - feel free to learn from it, but it's tailored to my specific needs and workflow.

## What is This?

A modular NixOS configuration that provides high-level feature flags (`modules.*`) instead of raw NixOS options. Set what you want (`modules.programs.zsh.enable = true`) and let implementations handle the details (shell integrations, plugins, etc.). The groups that hosts opt in to, such as `programming`, work by import: a profile imports a feature, and a host removes it with `disabledModules`.

## Quick Example

```nix
# hosts/<hostname>/configuration.nix
{
  imports = [
    ../../profiles/base.nix
    ../../profiles/hardware/amd.nix
    ../../profiles/environment/hyprland.nix
  ];

  modules = {
    packages.cli.enable = true;
    programs.git.enable = true;
    llm.codex.enable = true;
  };
}
```

## Architecture

```
Custom Options (modules.*)
    ↓
Implementations (opinionated logic)
    ↓
NixOS/Home Manager Options
```

**Key Concepts:**

- **Options** (`modules/<group>/options.nix`) - Define the public API contract
- **Implementations** (`modules/<group>/<feature>/nixos/`, `modules/<group>/<feature>/home/`) - Derive configuration decisions from custom options
- **Profiles** (`profiles/*`) - Preset option combinations with `utils.mkProfileDefault` (easily overridable)
- **Hosts** (`hosts/*`) - Machine-specific configurations

Each implementation file is a [flake-parts](https://flake.parts) module that stores a NixOS or Home Manager module under `flake.modules`. `parts/hosts.nix` gives every host all of them, and the enable flags decide what takes effect.

**Example Flow:**
```nix
# You enable:
modules.programs.zsh.enable = true;

# Implementation derives:
programs.zsh.enable = true;                     # Enable Zsh itself
home.shell.enableZshIntegration = true;         # Every Home Manager program with a Zsh integration picks this up
```

```nix
# A profile imports the feature:
imports = [ (libs.features "programming-elixir") ];

# Implementation derives:
home.packages = [ elixir expert ];                  # Toolchain and language server
programs.zed-editor.userSettings.auto_install_extensions.elixir = true;  # Zed reads modules.features.programming-elixir
```

A host removes an imported feature with `disabledModules = [ { key = "feature/programming-elixir"; } ];`.

## Project Structure

```
nixos-config/
├── flake.nix           # The flake-parts entry point
├── .tack/              # Inputs: pins.toml declares them, pins.lock.json locks them
├── parts/              # Flake outputs, one flake-parts module per concern
│   ├── hosts.nix       # Users, machines, and the modules of every host
│   ├── packages.nix
│   ├── modules.nix     # Enables flake.modules and loads modules/
│   ├── systems.nix
│   ├── treefmt.nix
│   └── checks/
├── modules/            # Features, grouped by domain
│   ├── <group>/
│   │   ├── options.nix             # Flags of the group (modules.<group>.*)
│   │   └── <feature>/
│   │       ├── nixos/<feature>.nix # NixOS implementation
│   │       ├── home/<feature>.nix  # Home Manager implementation
│   │       └── assets/             # Files that the implementations read
│   └── base/options/   # Options that belong to no group
├── lib/                # Helper functions
├── overlays/           # Package overlays and patches
├── hosts/              # Machine configurations
│   ├── panthera/       # Desktop workstation
│   ├── neofelis/       # Lab machine
│   ├── acinonyx/       # Laptop
│   ├── leopardus/      # Installer ISO
│   ├── otocolobus/     # WSL
│   ├── shared/         # Settings that several hosts use
│   └── template/       # Template for new hosts
├── profiles/           # Convenience presets
│   ├── base.nix
│   ├── hardware/
│   ├── environment/
│   └── role/
├── scripts/            # Installer and helper scripts
└── docs/               # Documentation
```

A group that has one feature, such as `stylix` and `packages`, keeps that feature's `nixos/` and `home/` directories directly in the group directory.

## Available Modules

All available options are defined in `modules/`. Each group declares its flags in one `options.nix`:

- `modules/hardware/options.nix` - CPU, GPU, battery, etc.
- `modules/system/options.nix` - System configuration (XDG, fonts, secrets, containers)
- `modules/stylix/options.nix` - Stylix theming configuration
- `modules/desktop/options/` - Desktop environments
- `modules/packages/options.nix` - Package collections (admin, cli, media, etc.)
- `modules/programs/options.nix` - Individual programs (zsh, git, firefox, zed, etc.)
- `modules/nix/options.nix` - Nix tooling (nix-index database)
- `modules/llm/options.nix` - LLM tools (Claude Code, Codex, OpenCode), Claude Desktop and MCP servers
- `modules/programming/options.nix` - Language toolchains and development tools
- `modules/base/options/monitors.nix` - Monitor configuration
- `modules/base/options/my.nix` - Personal paths configuration (~/.my, scripts, keys)

Each file contains clear option definitions with descriptions.

## Multi-Monitor Setup

```nix
modules.monitors = [
  {
    name = "eDP-1";
    primary = true;
    width = 2880;
    height = 1800;
    refreshRate = 90;
    scale = 1.5;
    hyprland.workspace = "main";
  }
  {
    name = "DP-4";
    width = 3440;
    height = 1440;
    refreshRate = 144;
    hyprland = {
      workspace = "workspace";
      position = "auto-right";
      vrr = 1;
    };
  }
];
```

See `modules/base/options/monitors.nix` and `modules/desktop/options/monitors.nix` for all options.

## Installation

### Bootable Installer (Recommended for Fresh Installs)

Build and use the unified installer ISO:

```bash
nix build .#installer
sudo dd if=result/iso/*.iso of=/dev/sdX bs=4M status=progress
```

Boot from USB and run `sudo menu`. The installer supports:
- **Disko method**: Automated, wipes entire disk (single-boot)
- **Manual method**: `parted` or `fdisk` plus a script (dual-boot safe)

See [hosts/leopardus/configuration.nix](hosts/leopardus/configuration.nix) for details.

### Manual Setup

**Note:** This is a personal config. If you want to use it as a base, you'll need to adapt it to your needs.

1. **Clone and enter:**
   ```bash
   git clone <repo-url> ~/nixos-config
   cd ~/nixos-config
   ```

2. **Update `parts/hosts.nix` with your information:**
   ```nix
   # User information
   mkUser = username: {
     inherit username;
     name = "<Your Full Name>";    # Your full name
     gitEmail = "<your-email>";    # Your git email
   };

   user = mkUser "<username>";     # Your username

   # Machine configuration
   machines = {
     <hostname> = mkMachine { };
   };
   ```

3. **Create your host:**
   ```bash
   cp -r hosts/template hosts/<hostname>
   nixos-generate-config --show-hardware-config > hosts/<hostname>/hardware-configuration.nix
   ```

4. **Edit configuration:**
   ```bash
   $EDITOR hosts/<hostname>/configuration.nix
   ```

5. **Track the new files.** Flakes only see files that Git tracks:
   ```bash
   git add hosts/<hostname>
   ```

6. **Build and switch:**
   ```bash
   sudo nixos-rebuild switch
   ```

**Note:** It's best to limit the number of cores and jobs to run when doing major upgrades by passing `--option cores <cores> --option max-jobs <jobs>`

## Profiles

Profiles are convenience wrappers that set multiple options at once with `utils.mkProfileDefault`. It sets a priority that a host overrides with a plain assignment:

```nix
# profiles/hardware/amd.nix
{ libs, ... }:

let
  inherit (libs) utils;
in
{
  modules.hardware = {
    cpu.amd.enable = utils.mkProfileDefault true;
    gpu.amd.enable = utils.mkProfileDefault true;
  };
}
```

Import profiles in your host's configuration:
```nix
imports = [
  ../../profiles/base.nix                   # Essential tools
  ../../profiles/hardware/laptop.nix        # Battery optimizations
  ../../profiles/hardware/amd.nix           # AMD CPU + GPU
  ../../profiles/environment/hyprland.nix
  ../../profiles/role/development.nix       # Full dev stack
];
```

Override as needed:
```nix
imports = [ ../../profiles/hardware/amd.nix ];
modules.hardware.gpu.amd.enable = false;        # Disable GPU part
```

## Development

**Format code:**
```bash
nix fmt
```

**Check the flake and the project checks:**
```bash
nix flake check
```

**Add or update inputs:**

The inputs live in `.tack/pins.toml`, and `flake.nix` declares none. `tack add <name> <url>` adds one and `tack update` moves the pins. `tack dedup` lists dependencies that exist in several revisions, and `[all_follow]` in `pins.toml` merges them. `dev update` updates the pins and the devenv inputs together.

**Add new module:**
1. Declare the flag in `modules/<group>/options.nix`. A group that hosts opt in to, such as `programming`, has no flags.
2. Create `modules/<group>/<feature>/nixos/<feature>.nix` or `home/<feature>.nix`, and define the module in it as `flake.modules.nixos.<group>-<feature>` or `flake.modules.homeManager.<group>-<feature>`
3. Use `lib.mkIf cfg.enable { ... }` pattern. For a group that hosts opt in to, add the group to `optInGroups` in `parts/hosts.nix` and import the feature in a profile with `libs.features "<group>-<feature>"`. The feature sets `modules.features.<group>-<feature>` to true, which other modules can read.
4. Run `git add` on the new files. The flake loads every `.nix` file under `modules/` by itself, and it only sees files that Git tracks, so an untracked module is silently not loaded.

## Documentation

- [hosts/leopardus/README.md](hosts/leopardus/README.md) - Bootable installer ISO (build, usage, NixOS references)
- [scripts/installer/README.md](scripts/installer/README.md) - Installer scripts documentation
- [docs/STORAGE_DESIGN.md](docs/STORAGE_DESIGN.md) - Storage architecture and configuration reference
- [PARTITIONING.md](docs/PARTITIONING.md) - Installation procedures
- [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) - Common issues
- Architecture details - see `modules/` structure

## License

Personal configuration - use at your own risk.

---

*Made with Nix*
