# The tailscale.serve module only covers Tailscale Services (svc:), not the node's own name
{ config, lib, ... }:
let
  cfg = config.services.tailscale-https;
in {
  options.services.tailscale-https.target = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "http://127.0.0.1:3000";
    description = "Local URL served at https://<host>.<tailnet>.ts.net/, tailnet only.";
  };

  config = lib.mkIf (cfg.target != null) {
    systemd.services.tailscale-https = {
      after = [ "tailscaled.service" ];
      wants = [ "tailscaled.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${lib.getExe config.services.tailscale.package} serve --bg --https=443 ${cfg.target}";
        # tailscaled may not be logged in yet at boot
        Restart = "on-failure";
        RestartSec = 10;
      };
    };
  };
}
