{ config, pkgs, ... }:

let
  keep = 5;
  state = "/var/lib/nix-maintenance";
  profiles = "${config.home-manager.users.andy.xdg.stateHome}/nix/profiles";
in {
  nix.gc = {
    automatic = true;
    dates = "Sun 03:00";
    persistent = true;
    # Prune the three named profiles separately. Do not delete all old generations.
    options = "";
  };
  nix.settings.auto-optimise-store = true;
  boot.loader.systemd-boot.configurationLimit = keep;

  # NixOS deduplicates the root, /home and /nix subvolumes by device.
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
  };

  # Run as the profile owner, before either a scheduled or manual collection.
  systemd.services.nix-gc-user-profiles = {
    description = "Retain recent Nix user and Home Manager generations";
    serviceConfig = {
      Type = "oneshot";
      User = "andy";
    };
    unitConfig.RequiresMountsFor = profiles;
    script = ''
      status=0
      for name in profile home-manager; do
        profile="${profiles}/$name"
        if [[ ! -L "$profile" ]]; then
          profile="/nix/var/nix/profiles/per-user/andy/$name"
        fi
        [[ -L "$profile" ]] || continue
        ${config.nix.package}/bin/nix-env --profile "$profile" \
          --delete-generations +${toString keep} || status=1
      done
      exit "$status"
    '';
  };

  systemd.services.nix-gc = {
    wants = [ "nix-gc-user-profiles.service" ];
    after = [ "nix-gc-user-profiles.service" ];
    serviceConfig.StateDirectory = "nix-maintenance";
    preStart = ''
      df -B1 --output=avail /nix/store | tail -1 > ${state}/before
      ${config.nix.package}/bin/nix-env --profile /nix/var/nix/profiles/system \
        --delete-generations +${toString keep}
    '';
    # For Type=oneshot, ExecStartPost runs after successful collection.
    postStart = ''
      before=$(cat ${state}/before)
      after=$(df -B1 --output=avail /nix/store | tail -1)
      delta=$((after - before))
      if [ "$delta" -lt 0 ]; then delta=0; fi
      printf '%s %s\n' "$(date +%s)" "$delta" > ${state}/last.tmp
      chmod 0644 ${state}/last.tmp
      mv ${state}/last.tmp ${state}/last
      systemctl --no-block start nix-gc-notify.service || true
    '';
  };

  # Never connect a root process to the user's notification bus.
  systemd.services.nix-gc-notify = {
    description = "Report Nix cleanup to the desktop";
    after = [ "nix-gc.service" ];
    serviceConfig = {
      Type = "oneshot";
      User = "andy";
    };
    script = ''
      bus="/run/user/$(id -u)/bus"
      [ -S "$bus" ] || exit 0
      export DBUS_SESSION_BUS_ADDRESS="unix:path=$bus"
      read -r timestamp bytes < ${state}/last
      amount=$(numfmt --to=iec-i --suffix=B "$bytes")
      ${pkgs.libnotify}/bin/notify-send -a "NixOS" "Cleanup complete" \
        "Free space increased by approximately $amount."
    '';
  };
}
