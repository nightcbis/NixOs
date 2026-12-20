{ config, pkgs, ... }:

let
  keep = 5;
  state = "/var/lib/nix-maintenance";
in {
  nix.gc = {
    automatic = true;
    dates = "Sun 03:00";
    persistent = true;
    # Prune only the system profile below. Never pass -d to the collector.
    options = "";
  };
  nix.settings.auto-optimise-store = true;
  boot.loader.systemd-boot.configurationLimit = keep;

  systemd.services.nix-gc = {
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
