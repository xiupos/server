{ arion, ... }: {
  imports = [
    arion.nixosModules.arion
    ../../modules/docker.nix
    ../../services/misskey-docker
    ../../services/misskey-docker/backup.nix
    ../../services/cloudflare-tunnel
    ../../services/grafana-alloy
    ../../services/grafana-alloy/docker.nix
    ../../services/grafana-alloy/postgres.nix
  ];

  # Networking
  networking.hostName = "misskey-main";

  # Secrets
  sops.defaultSopsFile = ../../secrets/stateful/misskey-main.yaml;

  # Misskey
  services.misskey-docker = {
    enable = true;
    name = "misskey-mk-main";
    url = "https://mk.xiupos.net/";
    imageTag = "2026.11.1";
  };

  # Misskey backup
  services.misskey-docker-backup = {
    enable = true;
    sopsFile = ../../secrets/stateful/rclone-backup.yaml;
  };

  # System state version
  system.stateVersion = "26.05";
}
