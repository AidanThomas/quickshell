# Quickshell for Hyprland

The flake exports a Home Manager module. Add it to your system flake's inputs:

```nix
inputs.quickshell-config.url = "github:AidanThomas/quickshell";
```

Import it in the Home Manager configuration for your user. This example
assumes `inputs` is in scope and Home Manager manages Hyprland.

```nix
home-manager.users.aidant = {
  imports = [ inputs.quickshell-config.homeManagerModules.default ];
  my.quickshell.mode = "local";
};
```

- **Local** is the default. Hyprland launches the writable checkout at
  `$XDG_CONFIG_HOME/quickshell`. Quickshell reloads QML edits there as you save
  them. Set `my.quickshell.localConfigDir` to an absolute path if you keep the
  checkout elsewhere.
- **Pinned** launches the exact source revision from your system flake's lock
  file. Set `my.quickshell.mode = "pinned"`, update the
  `quickshell-config` input when you want a newer revision, and rebuild.

The module starts Quickshell when Hyprland starts. Remove any existing Quickshell
autostart entry before activating the module. Switching modes takes effect
the next time Hyprland starts Quickshell.

The module installs Quickshell and Qt Lottie from this flake's Nixpkgs input,
and CAVA and curl from Home Manager's package set. To use the same Nixpkgs
revision as your host's unstable input, add this alongside the input URL:

```nix
inputs.quickshell-config.inputs.nixpkgs.follows = "nixpkgs-unstable";
```

Use `"nixpkgs"` instead to follow your host's main package set. Remove any
separate Quickshell package or wrapper when adopting the module.
Configure optional integrations on the host, including PipeWire,
NetworkManager, BlueZ, UPower, the wallpaper daemon, and the lockscreen's
`hyprlock` PAM service.

## Development

Run `nix develop` from this checkout to get Quickshell with Qt Lottie, QML tools
(`qmlformat`, `qmllint`), and the test commands. Edit the checkout directly
while Quickshell runs in local mode. The notification and disclosure tests
use a Wayland session, and the lockscreen test starts headless Sway and uses
the host's `/etc/pam.d/hyprlock` configuration.

```sh
nix develop -c bash tests/run-layout-policy.sh
```

Until the new flake files are tracked by Git, use `nix develop path:.`.
