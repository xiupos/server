{ ... }: {
  imports = [
    ../../services/tangled-knot
    ../../services/tangled-knot/backup.nix
    ../../services/cloudflare-tunnel
    ../../services/grafana-alloy
  ];

  # Networking
  networking.hostName = "knot";

  # Tangled knot
  services.tangled.knot-rs.settings = {
    server = {
      hostname = "knot.xiupos.net";
      admins = [ "did:plc:p5cgxzjckkjtwt7uwxwear4q" ];
    };
    contact.email = "me@xiupos.net";
  };

  # System state version
  system.stateVersion = "26.11";
}
