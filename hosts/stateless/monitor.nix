{ ... }: {
  imports = [
    ../../services/grafana-stack
    ../../services/grafana-stack/alerting.nix
    ../../services/grafana-stack/dashboards.nix
    ../../services/grafana-stack/homeassistant-dashboard.nix
    ../../services/grafana-alloy
    ../../services/grafana-alloy/rsyslog.nix
    ../../services/tailscale-https
  ];

  # Networking
  networking.hostName = "monitor";

  # Secrets
  sops.defaultSopsFile = ../../secrets/stateless/monitor.yaml;

  networking = {
    interfaces.eth0.ipv4.addresses = [{
      address = "10.0.0.17";
      prefixLength = 24;
    }];
    defaultGateway = "10.0.0.1";
  };

  # Grafana on https://monitor.<tailnet>.ts.net/
  services.tailscale-https.target = "http://127.0.0.1:3000";

  # System state version
  system.stateVersion = "26.05";
}
