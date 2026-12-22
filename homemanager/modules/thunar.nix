{ config, lib, pkgs, ... }:

{
  # Make Xfconf available on demand in this user's Hyprland session.
  xdg.dataFile."dbus-1/services/org.xfce.Xfconf.service".text = ''
    [D-BUS Service]
    Name=org.xfce.Xfconf
    Exec=${pkgs.xfconf}/lib/xfce4/xfconf/xfconfd
  '';
  xfconf.settings.thunar = {
    last-location-bar = "ThunarLocationButtons";
    misc-symbolic-icons-in-sidepane = true;
  };

  # Keep the stylesheet immutable. Only the palette changes when the user
  # applies a Quickshell preset. GTK reads it when a new process starts.
  gtk.gtk3.extraCss = ''
    @import url("file://${config.xdg.configHome}/gtk-3.0/quickshell-thunar-colors.css");
  '' + builtins.readFile ../dotfiles/thunar.css;

  home.activation.thunarPalette = lib.hm.dag.entryBetween
    [ "xfconfSettings" ] [ "linkGeneration" ] ''
      PATH="${pkgs.gawk}/bin:$PATH" run ${pkgs.bash}/bin/bash ${../dotfiles/quickshell/scripts/palette.sh} thunar
    '';
}
