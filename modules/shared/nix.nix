{ ... }:
{
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
  };

  nixpkgs.config.allowUnfree = true;

  # pulled in by libvirtd, CVE-2026-149223
  # fixed in v54.2 (unstable)
  nixpkgs.config.permittedInsecurePackages = [
    "cloud-hypervisor-53.1"
  ];

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
}
