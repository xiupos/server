{ config, lib, pkgs, ... }:
let
  names = lib.attrNames config.databases;
  secret = name: config.sops.secrets."db/${name}".path;
  psql = "${config.services.postgresql.package}/bin/psql";
in {
  sops.secrets = lib.genAttrs (map (name: "db/${name}") names) (secretName:
    let name = lib.removePrefix "db/" secretName; in {
      sopsFile = ../../secrets/shared/${name}.yaml;
      key = "password";
      owner = "postgres";
      restartUnits = [ "postgresql-passwords.service" ];
    });

  services.postgresql = {
    ensureDatabases = names;
    ensureUsers = map (name: { inherit name; ensureDBOwnership = true; }) names;
    # Clients come over the tailnet, whose addresses change when a host is rebuilt
    authentication = lib.mkForce (lib.concatMapStrings (name: ''
      host ${name} ${name} 100.64.0.0/10 scram-sha-256
      host ${name} ${name} fd7a:115c:a1e0::/48 scram-sha-256
    '') names);
  };

  # ensureUsers cannot set passwords
  systemd.services.postgresql-passwords = {
    after = [ "postgresql-setup.service" ];
    requires = [ "postgresql-setup.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "postgres";
    };
    script = lib.concatMapStrings (name: ''
      ${psql} -v ON_ERROR_STOP=1 <<'SQL'
      \set pw `cat ${secret name}`
      ALTER ROLE "${name}" PASSWORD :'pw';
      SQL
    '') names;
  };
}
