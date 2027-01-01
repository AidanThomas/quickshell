{
  description = "Quickshell configuration for Hyprland";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    {
      homeManagerModules.default = import ./quickshell.nix {
        inherit nixpkgs;
        pinnedSource = self.outPath;
      };

      devShells = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          quickshell = import ./quickshell-package.nix { inherit pkgs; };
        in
        {
          default = pkgs.mkShell {
            packages = [ quickshell ] ++ (with pkgs; [
              cava
              curl
              qt6.qtdeclarative
              bash
              coreutils
              dbus
              jq
              libnotify
              sway
            ]);
          };
        }
      );
    };
}
