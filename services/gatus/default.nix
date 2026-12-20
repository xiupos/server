{ config, lib, nodes, ... }:
let
  discord = [ { type = "discord"; } ];
  others = lib.filterAttrs (host: _: host != config.networking.hostName) nodes;

  # No alerts: a dead host at home is Grafana's job
  ssh = host: {
    name = host;
    group = "ssh";
    url = "tcp://${host}:22";
    conditions = [ "[CONNECTED] == true" ];
  };

  served = host: node: map (e: {
    inherit (e) name url;
    group = host;
    conditions = [ "[STATUS] == 200" ] ++ e.conditions;
    alerts = discord;
  }) node.config.monitoring.endpoints;
in {
  services.gatus = {
    enable = true;
    environmentFile = config.sops.templates."gatus.env".path;
    settings = {
      web.address = "127.0.0.1";

      alerting.discord = {
        webhook-url = "\${DISCORD_WEBHOOK_URL}";
        default-alert = {
          failure-threshold = 3;
          success-threshold = 2;
          send-on-resolved = true;
        };
      };

      endpoints = lib.mapAttrsToList (host: _: ssh host) others
        ++ lib.concatLists (lib.mapAttrsToList served nodes);
    };
  };

  sops.secrets."gatus/discord_webhook_url" = { };
  sops.templates."gatus.env" = {
    content = "DISCORD_WEBHOOK_URL=${config.sops.placeholder."gatus/discord_webhook_url"}";
    restartUnits = [ "gatus.service" ];
  };
}
