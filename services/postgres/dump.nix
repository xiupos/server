{ config, ... }:
let
  secret = name: config.sops.placeholder.${name};
in {
  services.postgresqlBackup = {
    enable = true;
    backupAll = true;
    compression = "zstd";
    compressionLevel = 3;
    # Started by the restic job instead, so the upload always follows the dump
    startAt = [ ];
  };

  sops.secrets = {
    "b2/key_id" = { };
    "b2/application_key" = { };
    "b2/bucket" = { };
    "restic/password" = { };
  };

  sops.templates = {
    "restic-b2.env".content = ''
      B2_ACCOUNT_ID=${secret "b2/key_id"}
      B2_ACCOUNT_KEY=${secret "b2/application_key"}
    '';
    "restic-b2.repo".content = "b2:${secret "b2/bucket"}:restic";
  };

  services.restic.backups.pgdb = {
    initialize = true;
    repositoryFile = config.sops.templates."restic-b2.repo".path;
    environmentFile = config.sops.templates."restic-b2.env".path;
    passwordFile = config.sops.secrets."restic/password".path;
    backupPrepareCommand = "${config.systemd.package}/bin/systemctl start postgresqlBackup.service";
    paths = [ config.services.postgresqlBackup.location ];
    exclude = [ "*.prev.*" "*.in-progress.*" ];
    pruneOpts = [ "--keep-daily 7" "--keep-weekly 4" "--keep-monthly 3" ];
    runCheck = true;
    timerConfig = {
      OnCalendar = "03:30";
      Persistent = true;
    };
  };

  monitoring.jobs.restic-backups-pgdb = 26 * 3600;
}
