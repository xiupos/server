{ config, ... }:
let
  secret = name: config.sops.placeholder.${name};

  rule = { uid, title, expr, summary, for ? "5m" }: {
    inherit uid title for;
    condition = "B";
    data = [
      {
        refId = "A";
        datasourceUid = "prometheus";
        relativeTimeRange = { from = 600; to = 0; };
        model = { refId = "A"; inherit expr; instant = true; };
      }
      {
        refId = "B";
        datasourceUid = "__expr__";
        model = {
          refId = "B";
          type = "threshold";
          expression = "A";
          conditions = [ { evaluator = { type = "gt"; params = [ 0 ]; }; } ];
        };
      }
    ];
    noDataState = "OK";
    execErrState = "Error";
    annotations = { inherit summary; };
  };
in {
  sops.secrets = {
    "grafana/discord_webhook_url" = { };
    "grafana/smtp_user" = { };
    "grafana/smtp_password" = { };
    "grafana/alert_email" = { };
  };

  # Grafana expands $VARS in provisioned contact points (not in rules), keeping these out of the public repo
  sops.templates."grafana.env".restartUnits = [ "grafana.service" ];
  sops.templates."grafana.env".content = ''
    GF_SMTP_USER=${secret "grafana/smtp_user"}
    GF_SMTP_PASSWORD=${secret "grafana/smtp_password"}
    ALERT_EMAIL=${secret "grafana/alert_email"}
    DISCORD_WEBHOOK_URL=${secret "grafana/discord_webhook_url"}
  '';
  systemd.services.grafana.serviceConfig.EnvironmentFile = config.sops.templates."grafana.env".path;

  monitoring.endpoints = [{
    name = "grafana";
    url = "${config.services.grafana.settings.server.root_url}api/health";
    conditions = [ "[BODY].database == ok" ];
  }];

  services.grafana.settings = {
    server.root_url = "https://${config.networking.hostName}.tail7b2934.ts.net/";
    smtp = {
      enabled = true;
      host = "smtp.mail.me.com:587";
      startTLS_policy = "MandatoryStartTLS";
      from_address = "noreply@xiupos.net";
      from_name = "Grafana";
    };
  };

  services.grafana.provision.alerting = {
    contactPoints.settings = {
      apiVersion = 1;
      contactPoints = [{
        orgId = 1;
        name = "owner";
        receivers = [
          { uid = "discord"; type = "discord"; settings.url = "$DISCORD_WEBHOOK_URL"; }
          { uid = "email"; type = "email"; settings.addresses = "$ALERT_EMAIL"; }
        ];
      }];
    };

    policies.settings = {
      apiVersion = 1;
      policies = [{
        orgId = 1;
        receiver = "owner";
        group_by = [ "alertname" "instance" ];
        repeat_interval = "12h";
      }];
    };

    rules.settings = {
      apiVersion = 1;
      groups = [{
        orgId = 1;
        name = "jobs";
        folder = "Alerts";
        interval = "1m";
        rules = [
          (rule {
            uid = "failed-unit";
            title = "Failed systemd unit";
            expr = ''max by (instance, name) (node_systemd_unit_state{state="failed"}) > 0'';
            summary = "{{ $labels.instance }}: {{ $labels.name }} failed";
          })
          (rule {
            uid = "stale-job";
            title = "Job has not succeeded recently";
            expr = "time() - job_last_success_timestamp_seconds > job_max_age_seconds";
            summary = "{{ $labels.instance }}: {{ $labels.unit }} last succeeded {{ humanizeDuration $values.A.Value }} ago";
            for = "0s";
          })
          (rule {
            uid = "host-silent";
            title = "Host stopped reporting";
            expr = "count by (instance) (node_uname_info offset 1h) unless count by (instance) (node_uname_info)";
            summary = "{{ $labels.instance }} has sent no metrics for 5 minutes";
          })
        ];
      }];
    };
  };
}
