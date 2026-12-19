{ config, pkgs, ... }:
let
  secret = name: config.sops.placeholder.${name};
  dest = "gdrive:Backup/Servers/pgdb";
in {
  sops.secrets = {
    "gdrive/client_id" = { };
    "gdrive/client_secret" = { };
    "gdrive/root_folder_id" = { };
    "gdrive/token" = { };
  };

  sops.templates."rclone-gdrive.conf" = {
    owner = "postgres";
    mode = "0400";
    content = ''
      [gdrive]
      type = drive
      scope = drive
      client_id = ${secret "gdrive/client_id"}
      client_secret = ${secret "gdrive/client_secret"}
      root_folder_id = ${secret "gdrive/root_folder_id"}
      token = ${secret "gdrive/token"}
    '';
  };

  # Name matched by the backup dashboard
  systemd.services.backup-pgdb-db-gdrive = {
    description = "Dump PostgreSQL databases to Google Drive";
    requires = [ "postgresql.service" ];
    after = [ "postgresql.service" "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ config.services.postgresql.package pkgs.rclone pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      User = "postgres";
      StateDirectory = "backup-pgdb";
      Nice = 19;
      IOSchedulingClass = "idle";
    };
    script = ''
      set -euo pipefail
      trap 'echo "backup: Failed" >&2' ERR

      # rclone writes refreshed tokens back to its config
      conf="$STATE_DIRECTORY/rclone.conf"
      install -m 0600 ${config.sops.templates."rclone-gdrive.conf".path} "$conf"

      dbs=$(psql -Atc "SELECT datname FROM pg_database WHERE NOT datistemplate AND datname <> 'postgres'")
      for db in $dbs; do
        daily="${dest}/$db/$db-$(date +%a).dump"
        pg_dump -Fc --compress=zstd "$db" | rclone --config "$conf" rcat "$daily"
        if [ "$(date +%d)" = 01 ]; then
          rclone --config "$conf" copyto "$daily" "${dest}/$db/$db-$(date +%Y-%m).dump"
        fi
        echo "dumped $db"
      done

      rclone --config "$conf" delete --min-age 100d \
        --include "*-[0-9][0-9][0-9][0-9]-[0-9][0-9].dump" "${dest}"

      echo "backup: Succeeded"
    '';
  };
  systemd.timers.backup-pgdb-db-gdrive = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "03:30";
      Persistent = true;
    };
  };
}
