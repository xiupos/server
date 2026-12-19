{ ... }: {
  imports = [
    ../../services/grafana-stack
    ../../services/grafana-stack/alerting.nix
    ../../services/grafana-stack/dashboards.nix
    ../../services/grafana-stack/homeassistant-dashboard.nix
    ../../services/grafana-alloy
    ../../services/grafana-alloy/rsyslog.nix
  ];

  # Networking
  networking.hostName = "monitor";

  # Secrets
  sops.defaultSopsFile = ../../secrets/monitor.yaml;

  networking = {
    interfaces.eth0.ipv4.addresses = [{
      address = "10.0.0.17";
      prefixLength = 24;
    }];
    defaultGateway = "10.0.0.1";
  };

  # System state version
  system.stateVersion = "26.05";
}
