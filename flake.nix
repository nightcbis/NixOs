{
  description = "NixOS and Home Manager for Luna and Nika";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    tmog = {
      url = "path:./modules/apps/tmog";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    chatgpt.url = "path:./modules/apps/chatgpt";

    hermes.url = "github:NousResearch/hermes-agent/v1.1.2";
    ollamaPkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = inputs@{ nixpkgs, home-manager, ... }:
    let
      sharedModules = [
        ./modules/boot.nix
        ./modules/maintenance.nix
        ./modules/wm.nix
        ./modules/user.nix
        ./modules/fonts.nix
        ./modules/bash.nix
        ./modules/common.nix

        ./modules/apps/bitwarden.nix
        ./modules/apps/appimage.nix
        ./modules/apps/yubikey.nix
        ./modules/apps/neovim.nix
        ./modules/apps/discord.nix
      ];

      mkHost = host: extraModules:
        nixpkgs.lib.nixosSystem {
          specialArgs = { inherit inputs; };

          modules = sharedModules ++ [
            ./hosts/${host}/configuration.nix

            home-manager.nixosModules.default
            {
              home-manager.extraSpecialArgs = { inherit inputs; };
              home-manager.users.andy = ./homemanager/${host}.nix;
            }
          ] ++ extraModules;
        };
    in {
      nixosConfigurations = {
        Luna = mkHost "luna" [
          ./modules/gaming.nix
          ./modules/apps/openrgb.nix
        ];

        Nika = mkHost "nika" [ ];
      };
    };
}
