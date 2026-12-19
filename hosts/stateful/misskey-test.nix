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
  networking.hostName = "misskey-test";

  # Secrets
  sops.defaultSopsFile = ../../secrets/stateful/misskey-test.yaml;

  # Misskey
  services.misskey-docker = {
    enable = true;
    name = "misskey-mk-dev";
    url = "https://mk-dev.xiupos.net/";
    imageTag = "2026.11.1";
    extraConfig = "proxy: http://127.0.0.1:3128";
  };

  # Misskey backup
  services.misskey-docker-backup = {
    enable = true;
    sopsFile = ../../secrets/stateful/rclone-backup.yaml;
  };

  # System state version
  system.stateVersion = "26.05";
}
