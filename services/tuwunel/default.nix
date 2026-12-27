{ config, ... }:
let
  systemctl = "${config.systemd.package}/bin/systemctl";
  secret = name: config.sops.placeholder.${name};
  # DynamicUser's real path
  dataDir = "/var/lib/private/${config.services.matrix-tuwunel.stateDirectory}";
  global = config.services.matrix-tuwunel.settings.global;
in {
  services.matrix-tuwunel = {
    enable = true;
    settings.global = {
      ip_source = "cf_connecting_ip";
      # For QR login
      oidc_native_auth = true;
      media_storage_providers = [ "r2" ];
      storage_provider.r2.s3 = {
        bucket = "tuwunel-matrix";
        region = "auto";
      };
      turn.cloudflare.token_file = "/run/credentials/tuwunel.service/cloudflare-turn-token";
    };
  };

  sops.secrets = {
    "r2/endpoint" = { };
    "r2/access_key_id" = { };
    "r2/secret_access_key" = { };
    "cloudflare/turn_key_id" = { };
    "cloudflare/turn_token".restartUnits = [ "tuwunel.service" ];
  };

  # Keeps credentials out of the store
  sops.templates."tuwunel.env" = {
    content = ''
      TUWUNEL_STORAGE_PROVIDER__R2__S3__ENDPOINT=${secret "r2/endpoint"}
      TUWUNEL_STORAGE_PROVIDER__R2__S3__KEY=${secret "r2/access_key_id"}
      TUWUNEL_STORAGE_PROVIDER__R2__S3__SECRET=${secret "r2/secret_access_key"}
      TUWUNEL_TURN__CLOUDFLARE__KEY_ID=${secret "cloudflare/turn_key_id"}
    '';
    restartUnits = [ "tuwunel.service" ];
  };
  systemd.services.tuwunel.serviceConfig = {
    EnvironmentFile = config.sops.templates."tuwunel.env".path;
    # DynamicUser can't own sops files
    LoadCredential = "cloudflare-turn-token:${config.sops.secrets."cloudflare/turn_token".path}";
  };

  monitoring.endpoints = [
    {
      name = "federation";
      url = "${global.well_known.client}/_matrix/federation/v1/version";
      conditions = [ "[BODY].server.name == Tuwunel" ];
    }
    { name = "delegation"; url = "https://${global.server_name}/.well-known/matrix/server"; }
  ];

  resticB2.repository = "matrix";

  # Consistent only while stopped
  services.restic.backups.matrix = config.resticB2.settings // {
    backupPrepareCommand = "${systemctl} stop tuwunel.service";
    backupCleanupCommand = "${systemctl} start tuwunel.service";
    paths = [ dataDir ];
    timerConfig = {
      OnCalendar = "04:30";
      Persistent = true;
    };
  };

  monitoring.jobs.restic-backups-matrix = 26 * 3600;
}
