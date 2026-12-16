{ pkgs, ... }:

{
  #Enable X11, Lightdm, Hyprland
  services.xserver.enable = true;
  services.xserver.displayManager.lightdm.enable = true;
  programs.hyprland.enable = true;

  #Auto-login
  services.displayManager.autoLogin.user = "andy";

  #Sound with pipewire
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  environment.systemPackages = with pkgs; [
    # Discord Canary supplies IconPixmap without the optional IconName.
    (quickshell.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace src/services/status_notifier/item.cpp \
          --replace-fail 'this->pIconName.requestUpdate();' \
                         'if (this->pIconName.exists()) this->pIconName.requestUpdate();'
      '';
    }))
    htop
    networkmanagerapplet
    hyprpaper #Wallpaper
    hyprlauncher #Launcher
    hyprshot #Screenshot
    nwg-clipman #Clipboard manager
    cliphist #Clipboard manager
    wl-clipboard #Clipboard manager alla 3 krävs
    dunst #Notification
    libnotify #För notifications
  ];
 
}

