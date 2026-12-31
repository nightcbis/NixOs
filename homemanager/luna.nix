{ 
  lib, pkgs, ...
}:

{
  imports = [
    ./home.nix
    ./modules/thunar.nix
    ./modules/hermes.nix
  ];

  # Recheck on directory changes without polling or restarting clients.
  systemd.user.paths.luna-xwayland-guard = {
    Unit.Description = "Watch Luna's X11 sockets";
    Path.PathChanged = "/tmp/.X11-unix";
    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.services.luna-xwayland-guard = {
    Unit.Description = "Restore a missing Xwayland socket from its live alternate";
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.python3}/bin/python3 ${./modules/xwayland-guard.py}";
    };
    Install.WantedBy = [ "default.target" ];
  };

  home.packages = [ pkgs.godot ];

  programs.neovide.enable = true;

  # Open text and source files in Neovide without changing the terminal editor
  # or replacing the writable defaults used by other desktop applications.
  xdg.configFile."hyprland-mimeapps.list".text = lib.generators.toINI { } {
    "Default Applications" = lib.genAttrs [
      "text/plain" "text/x-log" "text/markdown"
      "text/x-nix" "text/x-qml" "text/x-lua" "text/x-python" "text/x-shellscript"
      "text/x-csrc" "text/x-chdr" "text/x-c++src" "text/x-c++hdr"
      "text/x-java" "text/x-go" "text/rust" "text/javascript" "text/css"
      "text/x-makefile" "text/x-cmake"
      "application/json" "application/toml" "application/yaml"
    ] (_: "neovide.desktop");
  };

  systemd.user.services.quickshell-fd-monitor = {
    Unit.Description = "Record Quickshell descriptor usage and report exits";
    Service = {
      ExecStart = "${pkgs.python3}/bin/python3 -I ${./dotfiles/quickshell/scripts/fd-monitor.py} ${pkgs.libnotify}/bin/notify-send";
      UMask = "0077";
    };
    Install.WantedBy = [ "default.target" ];
  };

  home.file = {
    ".config/hypr/hyprland-autostart.lua".source = ./dotfiles/hyprland/luna/hyprland-autostart.lua;
    ".config/hypr/hyprland-input.lua".source = ./dotfiles/hyprland/luna/hyprland-input.lua;
    ".config/hypr/hyprland-monitors.lua".source = ./dotfiles/hyprland/luna/hyprland-monitors.lua;
    ".config/hypr/hyprland-workspace_rules-window_rules.lua".source = ./dotfiles/hyprland/luna/hyprland-workspace_rules-window_rules.lua;
  };
}
