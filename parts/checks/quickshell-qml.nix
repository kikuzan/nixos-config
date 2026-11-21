_:

{
  perSystem =
    { pkgs, nuPkgs, ... }:
    let
      inherit (pkgs) lib;

      qml = ../../modules/desktop/hyprland/home/quickshell/qml;

      qmlSource = lib.fileset.toSource {
        root = qml;
        fileset = qml;
      };

      qmlCheck = nuPkgs.writeNuBinChecked "quickshell-qml-check" { } ./quickshell-qml-check.nu;
    in
    {
      checks.quickshell-qml =
        pkgs.runCommandLocal "quickshell-qml-check"
          {
            LC_ALL = "C.UTF-8";
            nativeBuildInputs = [ pkgs.qt6.qtdeclarative ];
          }
          ''
            ${lib.getExe qmlCheck} \
              ${qmlSource} \
              ${pkgs.quickshell}/lib/qt-6/qml \
              ${pkgs.qt6.qtdeclarative}/lib/qt-6/qml
            touch "$out"
          '';
    };
}
