{ ... }: {
  imports = [
    ../../services/gatus
    ../../services/tailscale-https
    ../../services/grafana-alloy
  ];

  # Networking
  networking.hostName = "sentinel";

  # Gatus on https://sentinel.<tailnet>.ts.net/
  services.tailscale-https.target = "http://127.0.0.1:8080";

  # Not in the hive
  services.gatus.settings.endpoints = [{
    name = "intel2103";
    group = "proxmox";
    url = "tcp://intel2103:8006";
    conditions = [ "[CONNECTED] == true" ];
    alerts = [ { type = "discord"; } ];
  }];

  # System state version
  system.stateVersion = "26.05";
}
