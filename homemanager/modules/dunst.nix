{ config, lib, pkgs, ... }:

let
  theme = import ./theme.nix;
  # Solid stops from Quickshell's PanelSurface gradient.
  card = {
    background = theme.center;
    foreground = theme.text;
    frame_color = theme.edge;
    highlight = theme.accent;
    timeout = 5;
  };
in {
  # Refresh an existing live override after declarative theme changes.
  home.activation.quickshellDunst = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if [[ -f "${config.xdg.configHome}/dunst/dunstrc.d/90-quickshell.conf" ]]; then
      PATH="${lib.makeBinPath [ pkgs.gawk pkgs.dunst pkgs.systemd pkgs.bash ]}:$PATH" \
        run ${pkgs.bash}/bin/bash ${../dotfiles/quickshell/scripts/palette.sh} dunst \
        || echo "Could not refresh Quickshell notification colors" >&2
    fi
  '';

  services.dunst = {
    enable = true;
    settings = {
      global = {
        monitor = 1;
        follow = "none";
        origin = "top-right";
        offset = "(10, 10)";
        width = 360;
        height = "(68, 220)";
        notification_limit = 4;
        gap_size = 8;
        corner_radius = 10;
        frame_width = 1;
        padding = 13;
        horizontal_padding = 16;
        text_icon_padding = 12;
        icon_position = "left";
        max_icon_size = 36;
        icon_corner_radius = 7;

        font = "Roboto 10";
        markup = "full";
        format = "<b>%s</b>\\n%b";
        line_height = 3;
        alignment = "left";
        vertical_alignment = "center";

        progress_bar = true;
        progress_bar_height = 5;
        progress_bar_frame_width = 0;
        progress_bar_corner_radius = 2;
      };
      urgency_low = card // {
        foreground = theme.muted;
        frame_color = theme.middle;
      };
      urgency_normal = card;
      urgency_critical = card // {
        frame_color = theme.warning;
        highlight = theme.warning;
        foreground = theme.text;
      };
    };
  };
}
