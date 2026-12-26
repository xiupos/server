{ ... }: {
  imports = [
    ../../services/tranquil-pds
    ../../services/cloudflare-tunnel
    ../../services/grafana-alloy
  ];

  # Networking
  networking.hostName = "pds";

  # AT Protocol PDS
  services.tranquil-pds = {
    version = "0.9.1";
    settings = {
      server.hostname = "pds.xiupos.net";
      email.from_address = "noreply@xiupos.net";
    };
  };

  # System state version
  system.stateVersion = "26.11";
}
