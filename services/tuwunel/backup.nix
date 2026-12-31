{ config, pkgs, ... }:
let
  systemctl = "${config.systemd.package}/bin/systemctl";
  secret = name: config.sops.placeholder.${name};
  # DynamicUser's real path
  dataDir = "/var/lib/private/${config.services.matrix-tuwunel.stateDirectory}";
  mediaDir = "/var/cache/matrix-media";
  mediaBucket = config.services.matrix-tuwunel.settings.global.storage_provider.r2.s3.bucket;
in {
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

  sops.templates."matrix-media-backup.env".content = ''
    ${config.sops.templates."restic-b2.env".content}
    RCLONE_CONFIG_R2_TYPE=s3
    RCLONE_CONFIG_R2_PROVIDER=Cloudflare
    RCLONE_CONFIG_R2_ENDPOINT=${secret "r2/endpoint"}
    RCLONE_CONFIG_R2_ACCESS_KEY_ID=${secret "r2/access_key_id"}
    RCLONE_CONFIG_R2_SECRET_ACCESS_KEY=${secret "r2/secret_access_key"}
  '';

  systemd.tmpfiles.rules = [ "d ${mediaDir} 0700 root root -" ];

  services.restic.backups.matrix-media = config.resticB2.settings // {
    environmentFile = config.sops.templates."matrix-media-backup.env".path;
    # Server modtime saves a HEAD per object
    backupPrepareCommand = ''
      ${pkgs.rclone}/bin/rclone sync --config "" --use-server-modtime \
        r2:${mediaBucket} ${mediaDir}
    '';
    paths = [ mediaDir ];
    timerConfig = {
      # Not during the other job's prune
      OnCalendar = "05:30";
      Persistent = true;
    };
  };

  monitoring.jobs = {
    restic-backups-matrix = 26 * 3600;
    restic-backups-matrix-media = 26 * 3600;
  };
}
