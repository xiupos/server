{ pkgs, ... }: {
  # Networking
  services.tailscale.enable = true;
  services.tailscale.openFirewall = true;
  networking.firewall.trustedInterfaces = [ "tailscale0" ];

  # To prevent SSH disconnection during deployment
  systemd.services.tailscaled.restartIfChanged = false;
  systemd.services.dhcpcd.restartIfChanged = false;

  # SSH
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
  };
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHif68jHD25lpO2SPenEnXKxhBG69nO2J709/FP6XoTW me@xiupos.net larch25102"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBbaGyOys+aAPvovIOBC5Z+OnEW4UbjAFk+eI4oIZoVv openpgp:0x27FDCC52"
  ];

  # Cap the RAM journal
  services.journald.settings.Journal.RuntimeMaxUse = "50M";

  # Timezone
  time.timeZone = "Asia/Tokyo";

  # Localisation
  i18n.defaultLocale = "en_GB.UTF-8";

  # System packages
  environment.systemPackages = with pkgs; [
    vim
    git
    curl
    wget
    htop
    sops
    age
  ];

  # Nix settings
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
  };

  # Garbage collection
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # SOPS-Nix settings
  sops.age.keyFile = "/var/lib/sops-nix/key.txt";
}
