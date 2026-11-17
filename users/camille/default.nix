{ ... }:

{
  users.users.camille = {
    isNormalUser = true;
    description = "camille";
  };
  security.sudo.extraRules = [
    {
      users = [ "camille" ];
      commands = [
        {
          command = "/run/current-system/sw/bin/killall gdm";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

}
