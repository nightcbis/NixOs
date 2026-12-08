{ pkgs, ... }:

{ 
  users.users."andy" = {
    isNormalUser = true;
    description = "andy";
    extraGroups = [ "disk" "networkmanager" "wheel" "dialout" "tty" ];
    #Uses home manager istead
    packages = with pkgs; [ ];
  };

  #Move and split to two configs?
  home-manager = {
    users = {
     "andy" = import ../homemanager/home.nix;
    };
  };

}
