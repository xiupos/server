{ config, ... }: {
  services.postgresqlBackup = {
    enable = true;
    backupAll = true;
    # Lets restic deduplicate
    compression = "none";
    # Run by the restic job, before the upload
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
