{ nixpkgs, pinnedSource }:
{ config, lib, pkgs, ... }:

let
  cfg = config.my.quickshell;
  quickshellPkgs = nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  quickshell = import ./quickshell-package.nix { pkgs = quickshellPkgs; };
  configDir = if cfg.mode == "local" then cfg.localConfigDir else pinnedSource;
  command = "${lib.getExe quickshell} -p ${lib.escapeShellArg "${configDir}/shell.qml"}";
  hyprlandUsesLua = (config.wayland.windowManager.hyprland.configType or "hyprlang") == "lua";
in
{
  options.my.quickshell = {
    mode = lib.mkOption {
      type = lib.types.enum [ "local" "pinned" ];
      default = "local";
      description = "Whether to run the writable checkout or the locked flake source.";
    };

    localConfigDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.xdg.configHome}/quickshell";
      description = "Absolute path to the writable Quickshell checkout.";
    };
  };

  config = {
    home.packages = [
      quickshell
      pkgs.cava
      pkgs.curl
    ];

    wayland.windowManager.hyprland = lib.mkMerge [
      (lib.mkIf (!hyprlandUsesLua) {
        settings.exec-once = [ command ];
      })
      (lib.mkIf hyprlandUsesLua {
        extraConfig = ''
          hl.on("hyprland.start", function()
            hl.exec_cmd(${lib.generators.toLua { } command})
          end)
        '';
      })
    ];
  };
}
