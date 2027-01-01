{ pkgs }:

let
  inherit (pkgs.qt6) qtbase qtlottie;
in
pkgs.symlinkJoin {
  name = "quickshell-with-lottie";
  paths = [ pkgs.quickshell ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  inherit (pkgs.quickshell) meta;

  postBuild = ''
    for executable in quickshell qs; do
      wrapProgram "$out/bin/$executable" \
        --prefix NIXPKGS_QT6_QML_IMPORT_PATH : "${qtlottie}/${qtbase.qtQmlPrefix}" \
        --prefix QT_PLUGIN_PATH : "${qtlottie}/${qtbase.qtPluginPrefix}"
    done
  '';
}
