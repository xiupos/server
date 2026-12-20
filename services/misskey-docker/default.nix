{ config, pkgs, lib, ... }:
let
  cfg = config.services.misskey-docker;

  dbSecret = "db/${cfg.name}";
  # Misskey's user in the official image
  containerUid = 991;

  defaultYml = ''
    url: ${cfg.url}
    port: 3000

    db:
      host: pgdb
      port: 5432
      db: ${cfg.name}
      user: ${cfg.name}
      pass: "${config.sops.placeholder.${dbSecret}}"
      extra:
        statement_timeout: 0

    redis:
      host: 127.0.0.1
      port: 6379

    ${cfg.extraConfig}

    proxyBypassHosts:
      - api.deepl.com
      - api-free.deepl.com
      - www.recaptcha.net
      - hcaptcha.com
      - challenges.cloudflare.com

    id: 'aid'

    signToActivityPubGet: true
  '';
in {
  options.services.misskey-docker = {
    enable = lib.mkEnableOption "Misskey";
    name = lib.mkOption { type = lib.types.str; };
    url = lib.mkOption { type = lib.types.str; };
    imageTag = lib.mkOption { type = lib.types.str; };
    extraConfig = lib.mkOption { type = lib.types.lines; default = ""; };
  };

  config = lib.mkIf cfg.enable {
    monitoring.endpoints = [ { name = cfg.name; url = cfg.url; } ];

    virtualisation.arion.projects."${cfg.name}".settings = {
      project.name = cfg.name;

      services.web.service = {
        image = "misskey/misskey:${cfg.imageTag}";
        restart = "always";
        volumes = [
          "${config.sops.templates."${cfg.name}.yml".path}:/misskey/.config/default.yml:ro"
        ];
        network_mode = "host";
      };
    };

    # Daily restart of the Misskey web service to prevent memory leaks
    systemd.services."restart-${cfg.name}" = {
      description = "Daily restart of ${cfg.name} web service";
      serviceConfig.Type = "oneshot";
      script = "${pkgs.systemd}/bin/systemctl restart arion-${cfg.name}.service";
    };
    systemd.timers."restart-${cfg.name}" = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "04:00:00";
        Persistent = true;
      };
    };

    services.redis.servers."${cfg.name}" = {
      enable = true;
      port = 6379;
      bind = "127.0.0.1";
    };

    assertions = [{
      assertion = (config.databases.${cfg.name}.client or null) == config.networking.hostName;
      message = "databases.${cfg.name}.client must be ${config.networking.hostName}";
    }];

    sops.secrets.${dbSecret} = {
      sopsFile = ../../secrets/shared/${cfg.name}.yaml;
      key = "password";
    };

    sops.templates."${cfg.name}.yml" = {
      content = defaultYml;
      uid = containerUid;
      gid = containerUid;
      mode = "0400";
      restartUnits = [ "arion-${cfg.name}.service" ];
    };
  };
}
