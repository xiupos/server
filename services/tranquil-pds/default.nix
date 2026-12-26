{ config, lib, ... }:
let
  cfg = config.services.tranquil-pds;
  db = "pds";
  secret = name: config.sops.placeholder.${name};
in {
  options.services.tranquil-pds.version = lib.mkOption {
    type = lib.types.str;
    description = "Pinned package version.";
  };

  config.services.tranquil-pds = {
    enable = true;
    settings = {
      server = {
        host = "127.0.0.1";
        # cloudflared
        trusted_proxy_count = 1;
        enable_caddy_on_demand_tls = false;
        # Invite-only
        disable_account_verification_gate = true;
      };
      # Password via PGPASSWORD
      database = {
        url = "postgresql://${db}@pgdb:5432/${db}";
        max_connections = 10;
        min_connections = 1;
      };
      # Can't switch later
      storage = {
        backend = "s3";
        s3_bucket = "tranquil-pds";
      };
      # iCloud+ custom domain
      email.smarthost = {
        host = "smtp.mail.me.com";
        port = 587;
        tls = "starttls";
      };
    };
    environmentFiles = [ config.sops.templates."tranquil-pds.env".path ];
  };

  config.sops.secrets = {
    "tranquil/jwt_secret" = { };
    "tranquil/dpop_secret" = { };
    "tranquil/master_key" = { };
    "r2/endpoint" = { };
    "r2/access_key_id" = { };
    "r2/secret_access_key" = { };
    "icloud/username" = { };
    "icloud/app_password" = { };
    "db/${db}" = {
      sopsFile = ../../secrets/shared/${db}.yaml;
      key = "password";
    };
  };

  config.sops.templates."tranquil-pds.env" = {
    content = ''
      JWT_SECRET=${secret "tranquil/jwt_secret"}
      DPOP_SECRET=${secret "tranquil/dpop_secret"}
      MASTER_KEY=${secret "tranquil/master_key"}
      PGPASSWORD=${secret "db/${db}"}
      S3_ENDPOINT=${secret "r2/endpoint"}
      AWS_REGION=auto
      AWS_ACCESS_KEY_ID=${secret "r2/access_key_id"}
      AWS_SECRET_ACCESS_KEY=${secret "r2/secret_access_key"}
      MAIL_SMARTHOST_USERNAME=${secret "icloud/username"}
      MAIL_SMARTHOST_PASSWORD=${secret "icloud/app_password"}
    '';
    restartUnits = [ "tranquil-pds.service" ];
  };

  config.assertions = [
    {
      assertion = (config.databases.${db}.client or null) == config.networking.hostName;
      message = "databases.${db}.client must be ${config.networking.hostName}";
    }
    # One-way DB migrations
    {
      assertion = cfg.package.version == cfg.version;
      message = "tranquil-pds is ${cfg.package.version}, not ${cfg.version}";
    }
  ];

  config.monitoring.endpoints = [{
    name = "pds";
    url = "https://${cfg.settings.server.hostname}/xrpc/_health";
  }];
}
