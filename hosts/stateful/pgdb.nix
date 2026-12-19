{ ... }: {
  imports = [
    ../../services/postgres
    ../../services/postgres/pgbackrest.nix
    ../../services/postgres/dump.nix
    ../../services/grafana-alloy
    ../../services/grafana-alloy/postgres.nix
  ];

  # Networking
  networking.hostName = "pgdb";

  # Secrets
  sops.defaultSopsFile = ../../secrets/stateful/pgdb.yaml;

  # System state version
  system.stateVersion = "26.05";
}
