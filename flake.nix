{
  description = "ultsaza NixOS and home-manager configurations across machines";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # AGS v1 and swww, which the desktop scripts target, left current nixpkgs.
    nixpkgs-legacy.url = "github:NixOS/nixpkgs/nixos-25.05";
    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
      # Keep its own nixpkgs: the Node toolchain patches patchelf 0.19.2.
      inputs.home-manager.follows = "home-manager";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nixpkgs-legacy, home-manager, hermes-agent, ... }:
    let
      mkHome = { system, hostModule }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          modules = [
            ./modules/common.nix
            hostModule
          ];
        };
    in {
      packages.x86_64-linux = {
        hermes-agent = hermes-agent.packages.x86_64-linux.default;
        hermes-desktop = import ./nixos/hermes-desktop.nix {
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
          inherit hermes-agent;
        };
      };

      # NixOS: sudo nixos-rebuild switch --flake ~/nix-config#Mini
      nixosConfigurations.Mini = nixpkgs.lib.nixosSystem {
        modules = [
          ./nixos/mini.nix
          home-manager.nixosModules.home-manager
          {
            nixpkgs.hostPlatform = "x86_64-linux";
            nixpkgs.config.allowUnfree = true;
            nixpkgs.overlays = [
              (final: prev:
                let old = nixpkgs-legacy.legacyPackages.x86_64-linux;
                in {
                  ags_1 = old.ags_1 or old.ags;
                  # Renamed to awww since; scripts rely on the old name and cache layout.
                  inherit (old) swww;
                })
              (import ./nixos/overlay.nix)
            ];
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "backup";
            home-manager.users.ultsaza.home.packages = [
              self.packages.x86_64-linux.hermes-agent
              self.packages.x86_64-linux.hermes-desktop
            ];
            home-manager.users.ultsaza.imports = [
              ./modules/common.nix
              ./hosts/mini.nix
            ];
          }
        ];
      };

      # Standalone home-manager on non-NixOS machines.
      homeConfigurations = {
        "ultsaza@Mini" = mkHome {
          system = "x86_64-linux";
          hostModule = ./hosts/mini.nix;
        };
      };
    };
}
