{
  flake.modules.homeManager.desktop-hyprland =
    {
      osConfig,
      config,
      lib,
      pkgs,
      ...
    }:

    # Reference: <https://github.com/hyprwm/Hyprland/blob/main/example/hyprland.lua>

    let
      cfg = osConfig.modules.desktop.hyprland;
      inherit (cfg) terminal;

      hyprctl = "${pkgs.hyprland}/bin/hyprctl";
      jq = "${pkgs.jq}/bin/jq";

      hypr-toggle-focus-layer = pkgs.writeShellScript "hypr-toggle-focus-layer" ''
        if ${hyprctl} activewindow -j | ${jq} -e '.floating' > /dev/null; then
          ${hyprctl} dispatch 'hl.dsp.focus({ window = "tiled" })'
        else
          ${hyprctl} dispatch 'hl.dsp.focus({ window = "floating" })'
        fi
      '';

      systemScratchpad = "system";

      # Config-derived values the lua files read via `require("vars")`.
      varsLua = ''
        return {
          menu          = "rofi -show drun",
          fileManager   = "dolphin",
          terminal      = "${terminal.command}",
          terminalClass = "${terminal.class}",
          editor        = "zeditor",
          ai            = "claude-desktop",
          webBrowser    = "firefox",
          mediaPlayer   = "spotify",

          quickshell    = "${pkgs.quickshell}/bin/quickshell",
          toggleFocus   = "${hypr-toggle-focus-layer}",

          systemScratchpad = "${systemScratchpad}",
          systemWorkspace  = "special:${systemScratchpad}",

          clipMan        = "clipse",
          clipManEnabled = ${lib.boolToString config.services.clipse.enable},
        }
      '';
    in
    {
      config = lib.mkIf cfg.enable {
        wayland.windowManager.hyprland.extraLuaFiles = {
          vars = {
            content = varsLua;
            autoLoad = false;
          };

          binds = ./lua/binds.lua;
          autostart = ./lua/autostart.lua;
          workspaces = ./lua/workspaces.lua;
        };
      };
    };
}
