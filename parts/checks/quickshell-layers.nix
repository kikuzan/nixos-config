_:

{
  perSystem =
    { pkgs, nuPkgs, ... }:
    let
      inherit (pkgs) lib;

      qml = ../../modules/home/desktop/hyprland/quickshell/qml;

      qmlSource = lib.fileset.toSource {
        root = qml;
        fileset = qml;
      };

      layersCheck = nuPkgs.writeNuBinChecked "quickshell-layers-check" { } ./quickshell-layers-check.nu;
    in
    {
      # The layering the directories describe, enforced so it cannot quietly rot.
      checks.quickshell-layers = pkgs.runCommandLocal "quickshell-layers-check" { } ''
        ${lib.getExe layersCheck} ${qmlSource}
        touch "$out"
      '';
    };
}
