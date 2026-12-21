{
  description = "A very basic flake";

  inputs = {
    #nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    # Qwen 4 needs Ollama >= 0.40.21. Keep the OS on 26.05.
    ollamaPkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    hermes.url = "github:NousResearch/hermes-agent";


    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    tmog = {
      url = "path:./modules/apps/tmog";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    chatgpt = {
      url = "path:./modules/apps/chatgpt";
    };

    home-manager = {
      #url = "github:nix-community/home-manager";
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ self, nixpkgs, ollamaPkgs, home-manager, zen-browser, tmog, chatgpt, ... }:
    let 
    sharedModules  = [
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
    in {
      nixosConfigurations.Luna = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = sharedModules ++ [ 
          ./hosts/luna/configuration.nix 
    	  ./modules/gaming.nix
  	  ./modules/apps/openrgb.nix
  	  home-manager.nixosModules.default {
  	    home-manager = {
              extraSpecialArgs.ollama = ollamaPkgs.legacyPackages.x86_64-linux.ollama-vulkan;
              extraSpecialArgs.hermes = inputs.hermes.packages.x86_64-linux.default;
  	      users.andy = ./homemanager/luna.nix;
  	    };
          }
        ];
      };
      nixosConfigurations.Nika = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = sharedModules ++ [
          ./hosts/nika/configuration.nix
          home-manager.nixosModules.default {
  	    home-manager = {
  	      users.andy = ./homemanager/nika.nix;
            };
          }
        ];
      };
    };
}
