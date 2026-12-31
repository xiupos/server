{ config, tangled, ... }:
let
  systemctl = "${config.systemd.package}/bin/systemctl";
  cfg = config.services.tangled.knot-rs;
in {
  imports = [ tangled.nixosModules.knot-rs ];

  services.tangled.knot-rs = {
    enable = true;
    # SSH only via tailscale0, a trusted interface
    openFirewall = false;
    environmentFile = config.sops.templates."knot.env".path;
    settings = {
      atproto.plc_directory = "https://plc.directory";
      git.object_format = "sha1";
      # Only the tunnel reaches the listener
      xrpc.trusted_proxy_header = "cf-connecting-ip";
    };
  };

  sops.secrets."knot/master_key" = { };

  sops.templates."knot.env" = {
    content = "KNOT_MASTER_KEY=${config.sops.placeholder."knot/master_key"}";
    restartUnits = [ "knot-rs.service" ];
  };

  monitoring.endpoints = [
    { name = "knot"; url = "https://${cfg.settings.server.hostname}/xrpc/_health"; }
  ];

  resticB2.repository = "knot";

  # Git is the database: consistent only while stopped
  services.restic.backups.knot = config.resticB2.settings // {
    backupPrepareCommand = "${systemctl} stop knot-rs.service";
    backupCleanupCommand = "${systemctl} start knot-rs.service";
    paths = [ cfg.stateDir ];
    timerConfig = {
      OnCalendar = "04:45";
      Persistent = true;
    };
  };

  monitoring.jobs.restic-backups-knot = 26 * 3600;
}
