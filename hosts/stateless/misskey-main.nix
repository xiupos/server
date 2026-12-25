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
  networking.hostName = "misskey-main";

  # Misskey
  services.misskey-docker = {
    enable = true;
    name = "misskey-mk-main";
    url = "https://mk.xiupos.net/";
    imageTag = "2026.12.0";
  };

  # System state version
  system.stateVersion = "26.05";
}
