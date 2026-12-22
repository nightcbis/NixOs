{ ... }:

{
  users.users.andy = {
    isNormalUser = true;
    description = "andy";
    extraGroups = [ "disk" "networkmanager" "wheel" "dialout" "tty" ];
  };
}
