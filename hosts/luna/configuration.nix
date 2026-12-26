# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ lib, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan. And the shared configuration.
      ./hardware-configuration.nix
    ];

  networking.hostName = "Luna"; # Define your hostname.
  # Ignore brief HDMI disconnects while the Samsung display enters standby.
  boot.kernelParams = [ "amdgpu.hdmi_hpd_debounce_delay_ms=1500" ];

  services.searx = {
    enable = true;
    settings = {
      server = {
        bind_address = "127.0.0.1";
        port = 8888;
        secret_key = "$SEARX_SECRET_KEY";
      };
      search.formats = [ "html" "json" ];
    };
  };

  # searx-init substitutes this value into the private settings file in /run.
  systemd.services.searx-init.script = lib.mkBefore ''
    SEARX_SECRET_KEY="$(${pkgs.openssl}/bin/openssl rand -hex 32)"
    export SEARX_SECRET_KEY
  '';

  #Power Button
  services.logind.settings.Login.HandlePowerKey = "suspend";

  environment.systemPackages = with pkgs; [
    arduino-ide #Arduino
    gimp #Image editor
    plasticity #3D Program
    github-desktop #Desktop app for git.
    mqtt-explorer #MQTT
    prusa-slicer #Prusa Slicer
    lycheeslicer #SLA Slicer
    zmk-studio #Editor for keyboard
    blender #Blender 3D model program
  ];
}
