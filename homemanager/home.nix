{ config, lib, pkgs, inputs, ... }:

let
  palette = import ./modules/theme.nix;
  rgb = key: lib.removePrefix "#" palette.${key};
in
{
  nixpkgs = {
    config = {
      allowUnfree = true;
    };
  };

  imports = [
    ./modules/kitty.nix
    ./modules/dunst.nix
  ];

  # Home Manager needs a bit of information about you and the paths it should
  # manage.
  home.username = "andy";
  home.homeDirectory = "/home/andy";

  # This value determines the Home Manager release that your configuration is
  # compatible with. This helps avoid breakage when a new Home Manager release
  # introduces backwards incompatible changes.
  #
  # You should not change this value, even if you update Home Manager. If you do
  # want to update the value, then make sure to first check the Home Manager
  # release notes.
  home.stateVersion = "26.05"; # Please read the comment before changing.

  # Keep host-specific browser and mail associations in the writable MIME file.
  home.activation.thunarFolderDefault = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${pkgs.xdg-utils}/bin/xdg-mime default thunar.desktop inode/directory
  '';

  #Cursor
  home.file.".icons/default".source = "${pkgs.vanilla-dmz}/share/icons/Vanilla-DMZ";

  #Show linenumbers in neovim
  programs.neovim.extraConfig = ''
    set number
    '';

  services.udiskie = {
    enable = true;
    automount = true;
    notify = true;
    tray = "auto";
  };
  
  gtk = {
    enable = true;
    colorScheme = "dark";
  };

  # The home.packages option allows you to install Nix packages into your
  # environment.
  home.packages = with pkgs; [
    (writeShellApplication {
      name = "panel-storage";
      runtimeInputs = [ python3 systemd util-linux ];
      text = "exec python3 -I ${./dotfiles/quickshell/scripts/panel-storage.py}";
    })
  ];

  # Home Manager is pretty good at managing dotfiles. The primary way to manage
  # plain files is through 'home.file'.
  home.file = {
    ".config/quickshell".source = ./dotfiles/quickshell;
    # Read-only fallback for hosts without a local checkout.
    ".config/quickshell-theme.nix".source = ./modules/theme.nix;
    ".config/hypr/shell-borders.lua".source = pkgs.writeText "shell-borders.lua" ''
      return {
        active_border = { colors = {"rgba(${rgb "borderStart"}ee)", "rgba(${rgb "borderEnd"}ee)"}, angle = 45 },
        inactive_border = "rgba(${rgb "borderInactive"}aa)",
      }
    '';

    #These are shared but some are not shared, so check luna.nix and nika.nix too
    ".config/hypr/hyprpaper.conf".source = ./dotfiles/hyprland/shared/hyprpaper.conf;
    ".config/hypr/hyprland.lua".source = ./dotfiles/hyprland/shared/hyprland.lua;
    ".config/hypr/hyprland-etc.lua".source = ./dotfiles/hyprland/shared/hyprland-etc.lua;
   };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
}  
