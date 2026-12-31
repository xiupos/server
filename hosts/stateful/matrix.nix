{ ... }: {
  imports = [
    ../../services/tuwunel
    ../../services/tuwunel/backup.nix
    ../../services/cloudflare-tunnel
    ../../services/grafana-alloy
  ];

  # Networking
  networking.hostName = "matrix";

  # Matrix
  services.matrix-tuwunel.settings.global = {
    server_name = "xiupos.net";
    well_known = {
      client = "https://matrix.xiupos.net";
      server = "matrix.xiupos.net:443";
    };
  };

  # System state version
  system.stateVersion = "26.05";
}
