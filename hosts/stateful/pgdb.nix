{ ... }: {
  imports = [
    ../../services/postgres
    ../../services/postgres/pgbackrest.nix
    ../../services/postgres/dump.nix
    ../../services/postgres/databases.nix
    ../../services/grafana-alloy
    ../../services/grafana-alloy/postgres.nix
  ];

  # Networking
  networking.hostName = "pgdb";

  # System state version
  system.stateVersion = "26.05";
}
