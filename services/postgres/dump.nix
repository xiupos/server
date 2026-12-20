{ config, ... }: {
  services.postgresqlBackup = {
    enable = true;
    backupAll = true;
    compression = "zstd";
    compressionLevel = 3;
    # Started by the restic job instead, so the upload always follows the dump
    startAt = [ ];
  };

  resticB2.repository = "restic";

  services.restic.backups.pgdb = config.resticB2.settings // {
    backupPrepareCommand = "${config.systemd.package}/bin/systemctl start postgresqlBackup.service";
    paths = [ config.services.postgresqlBackup.location ];
    exclude = [ "*.prev.*" "*.in-progress.*" ];
    timerConfig = {
      OnCalendar = "03:30";
      Persistent = true;
    };
  };

  monitoring.jobs.restic-backups-pgdb = 26 * 3600;
}
