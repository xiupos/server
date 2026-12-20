{ config, ... }:
let
  systemctl = "${config.systemd.package}/bin/systemctl";
  # DynamicUser's real path
  dataDir = "/var/lib/private/${config.services.matrix-tuwunel.stateDirectory}";
in {
  services.matrix-tuwunel = {
    enable = true;
    settings.global = {
      ip_source = "cf_connecting_ip";
      # For QR login
      oidc_native_auth = true;
    };
  };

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
