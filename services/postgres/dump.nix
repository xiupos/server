{ config, pkgs, ... }:
let
  secret = name: config.sops.placeholder.${name};
in {
  sops.secrets = {
    "b2/key_id" = { };
    "b2/application_key" = { };
    "b2/bucket" = { };
  };

  sops.templates."rclone-b2.conf" = {
    owner = "postgres";
    mode = "0400";
    content = ''
      [b2]
      type = b2
      account = ${secret "b2/key_id"}
      key = ${secret "b2/application_key"}

      [dest]
      type = alias
      remote = b2:${secret "b2/bucket"}/pgdb
    '';
  };

  # Name matched by the backup dashboard
  systemd.services.backup-pgdb-db-b2 = {
    description = "Dump PostgreSQL databases to Backblaze B2";
    requires = [ "postgresql.service" ];
    after = [ "postgresql.service" "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ config.services.postgresql.package pkgs.rclone pkgs.coreutils ];
    environment.RCLONE_CONFIG = config.sops.templates."rclone-b2.conf".path;
    serviceConfig = {
      Type = "oneshot";
      User = "postgres";
      Nice = 19;
      IOSchedulingClass = "idle";
    };
    script = ''
      set -euo pipefail
      trap 'echo "backup: Failed" >&2' ERR

      dbs=$(psql -Atc "SELECT datname FROM pg_database WHERE NOT datistemplate AND datname <> 'postgres'")
      for db in $dbs; do
        daily="dest:$db/$db-$(date +%a).dump"
        pg_dump -Fc --compress=zstd "$db" | rclone rcat "$daily"
        if [ "$(date +%d)" = 01 ]; then
          rclone copyto "$daily" "dest:$db/$db-$(date +%Y-%m).dump"
        fi
        echo "dumped $db"
      done

      rclone delete --min-age 100d --include "*-[0-9][0-9][0-9][0-9]-[0-9][0-9].dump" dest:

      echo "backup: Succeeded"
    '';
  };
  systemd.timers.backup-pgdb-db-b2 = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "03:30";
      Persistent = true;
    };
  };
}
