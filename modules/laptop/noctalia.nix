{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    playerctl
  ];

  programs.umbriel.enable = true;

  programs.noctalia = {
    enable = true;
    systemd.enable = true;
    systemd.target = "umbriel-session.target";
    recommendedServices.enable = true;
  };
}
