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
    # Let new streams follow the default instead of restoring old app routes.
    wireplumber.extraConfig."51-audio-routing" = {
      "wireplumber.settings"."node.stream.restore-target" = false;
    };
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
    pulseaudio # pactl client for PipeWire's PulseAudio compatibility server
    (writeShellApplication {
      name = "switch-audio-output";
      runtimeInputs = [ pulseaudio gnugrep ];
      text = ''
        target="$1"
        pactl set-default-sink "$target"
        streams=$(pactl list short sink-inputs)
        failed=0
        while read -r id rest; do
          [[ -n "$id" && -n "$rest" ]] || continue
          if ! pactl move-sink-input "$id" "$target"; then
            # A stream may have ended while switching.
            current=$(pactl list short sink-inputs)
            if grep -qw "^$id" <<< "$current"; then
              failed=1
            fi
          fi
        done <<< "$streams"
        exit "$failed"
      '';
    })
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

