{ config, pkgs, lib, ... }:
let
  cfg = config.services.misskey-docker;

  dbSecret = "db/${cfg.name}";
  # Misskey's user in the official image
  containerUid = 991;

  dbBlock = if cfg.localDatabase then ''
    db:
      host: 127.0.0.1
      port: 5432
      db: ${cfg.name}
      user: postgres
      extra:
        statement_timeout: 0
  '' else ''
    db:
      host: pgdb
      port: 5432
      db: ${cfg.name}
      user: ${cfg.name}
      pass: "${config.sops.placeholder.${dbSecret}}"
      extra:
        statement_timeout: 0
  '';

  defaultYml = ''
    url: ${cfg.url}
    port: 3000

    ${dbBlock}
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

  configPath =
    if cfg.localDatabase then "/etc/${cfg.name}/default.yml"
    else config.sops.templates."${cfg.name}.yml".path;
in {
  options.services.misskey-docker = {
    enable = lib.mkEnableOption "Misskey";
    name = lib.mkOption { type = lib.types.str; };
    url = lib.mkOption { type = lib.types.str; };
    imageTag = lib.mkOption { type = lib.types.str; };
    sharedBuffers = lib.mkOption { type = lib.types.str; default = "2GB"; };
    extraConfig = lib.mkOption { type = lib.types.lines; default = ""; };
    localDatabase = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Run PostgreSQL on this host instead of using the database named after the instance on pgdb.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      virtualisation.arion.projects."${cfg.name}".settings = {
        project.name = cfg.name;

        services.web.service = {
          image = "misskey/misskey:${cfg.imageTag}";
          restart = "always";
          volumes = [
            "${configPath}:/misskey/.config/default.yml:ro"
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
    }

    (lib.mkIf cfg.localDatabase {
      environment.etc."${cfg.name}/default.yml".text = defaultYml;

      services.postgresql = {
        enable = true;
        package = pkgs.postgresql_18;
        ensureDatabases = [ cfg.name ];
        authentication = pkgs.lib.mkForce ''
          local all all trust
          host  all all 127.0.0.1/32 trust
          host  all all ::1/128 trust
        '';
        settings = {
          shared_buffers = cfg.sharedBuffers;
          max_wal_size = "4GB";
        };
      };
    })

    (lib.mkIf (!cfg.localDatabase) {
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
    })
  ]);
}
