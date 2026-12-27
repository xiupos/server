{ ... }: {
  imports = [
    ../../services/mcp-proxy
    ../../services/cloudflare-tunnel
    ../../services/grafana-alloy
  ];

  # Networking
  networking.hostName = "mcp";

  # System state version
  system.stateVersion = "26.11";
}
