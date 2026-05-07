{
  description = "Codex for Linux and NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems = f: nixpkgs.lib.genAttrs systems f;

      perSystem = system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };

          codexNativeNodeModules =
            pkgs.callPackage ./linux-packaging/native-node-modules.nix { };

          codexDesktop = pkgs.callPackage ./linux-packaging/desktop.nix {
            nativeNodeModules = codexNativeNodeModules;
          };

          codexComputerUsePlugin = pkgs.callPackage ./computer-use/plugin.nix { };
          codexComputerUseGnomeExtension =
            pkgs.callPackage ./computer-use/gnome-extension.nix { };

          codexDesktopWithComputerUse =
            pkgs.callPackage ./linux-packaging/desktop-with-computer-use.nix {
              codexDesktop = codexDesktop;
              computerUsePlugin = codexComputerUsePlugin;
              computerUseGnomeExtension = codexComputerUseGnomeExtension;
            };
        in
        {
          packages = {
            default = codexDesktop;
            codex-desktop = codexDesktop;
            codex-desktop-native-node-modules = codexNativeNodeModules;
            codex-computer-use-plugin = codexComputerUsePlugin;
            codex-computer-use-gnome-extension = codexComputerUseGnomeExtension;
            codex-desktop-with-computer-use = codexDesktopWithComputerUse;
          };

          apps.default = {
            type = "app";
            program = "${codexDesktop}/bin/codex-desktop";
          };

          devShells.default = pkgs.mkShell {
            packages = [
              pkgs.asar
              pkgs.autoPatchelfHook
              pkgs.busybox
              pkgs.electron
              pkgs.jq
              pkgs.nodejs
              pkgs.p7zip
              pkgs.patchelf
              pkgs.unzip
            ];
          };
        };
    in
    {
      packages = forAllSystems (system: (perSystem system).packages);
      apps = forAllSystems (system: (perSystem system).apps);
      devShells = forAllSystems (system: (perSystem system).devShells);
    };
}
