{ arion, ... }: {
  imports = [
    arion.nixosModules.arion
    ../../modules/docker.nix
    ../../services/misskey-docker
    ../../services/cloudflare-tunnel
    ../../services/grafana-alloy
    ../../services/grafana-alloy/docker.nix
  ];

  # Networking
  networking.hostName = "misskey-test";

  # Misskey
  services.misskey-docker = {
    enable = true;
    name = "misskey-mk-dev";
    url = "https://mk-dev.xiupos.net/";
    imageTag = "2026.11.1";
    extraConfig = "proxy: http://127.0.0.1:3128";
    localDatabase = false;
  };

  # System state version
  system.stateVersion = "26.05";
}
