{ config, ... }:
let
  secret = name: config.sops.placeholder.${name};
in {
  sops.secrets = {
    "r2/endpoint" = { };
    "r2/access_key_id" = { };
    "r2/secret_access_key" = { };
    "pgbackrest/cipher_pass" = { };
  };

  # The module forbids secrets in the store
  sops.templates."pgbackrest-secrets.conf" = {
    path = "/etc/pgbackrest/conf.d/secrets.conf";
    owner = "pgbackrest";
    group = "pgbackrest";
    mode = "0440";
    content = ''
      [global]
      repo1-s3-endpoint=${secret "r2/endpoint"}
      repo1-s3-key=${secret "r2/access_key_id"}
      repo1-s3-key-secret=${secret "r2/secret_access_key"}
      repo1-cipher-pass=${secret "pgbackrest/cipher_pass"}
    '';
  };

  services.pgbackrest = {
    enable = true;
    settings = {
      compress-type = "zst";
      process-max = 2;
      start-fast = true;
      # Pushes WAL in parallel so bursts such as a restore do not pile up
      archive-async = true;
      spool-path = "/var/spool/pgbackrest";
    };
    commands.archive-push.process-max = 4;
    repos.r2 = {
      type = "s3";
      s3-bucket = "backup";
      s3-region = "auto";
      s3-uri-style = "path";
      path = "/pgbackrest";
      cipher-type = "aes-256-cbc";
      retention-full = 4;
      retention-archive-type = "full";
      retention-archive = 2;
      retention-diff = 6;
      bundle = true;
      block = true;
    };
    stanzas.default.jobs = {
      full = { schedule = "Sun 02:30"; type = "full"; };
      diff = { schedule = "Mon..Sat 02:30"; type = "diff"; };
    };
  };

  services.postgresql.settings.archive_timeout = 60;

  systemd.tmpfiles.rules = [ "d /var/spool/pgbackrest 0750 postgres postgres -" ];
  # archive_command runs inside postgresql.service, which has ProtectSystem=strict
  systemd.services.postgresql.serviceConfig.ReadWritePaths = [ "/var/spool/pgbackrest" ];

  monitoring.jobs = {
    pgbackrest-default-full = 8 * 86400;
    # No diff on Sundays
    pgbackrest-default-diff = 50 * 3600;
  };
}
