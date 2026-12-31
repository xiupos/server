{ config, ... }:
let
  systemctl = "${config.systemd.package}/bin/systemctl";
in {
  resticB2.repository = "knot";

  # Consistent only while stopped
  services.restic.backups.knot = config.resticB2.settings // {
    backupPrepareCommand = "${systemctl} stop knot-rs.service";
    backupCleanupCommand = "${systemctl} start knot-rs.service";
    paths = [ config.services.tangled.knot-rs.stateDir ];
    timerConfig = {
      OnCalendar = "04:45";
      Persistent = true;
    };
  };

  monitoring.jobs.restic-backups-knot = 26 * 3600;
}
