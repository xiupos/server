colmena := "nix run --accept-flake-config github:nix-community/colmena --"

check: check-secrets
  nix flake check

# Every secret must stay decryptable with the recovery YubiKey
check-secrets:
  #!/bin/sh
  key=$(sed -n 's/^  - &yubikey //p' .sops.yaml)
  test -n "$key" || { echo "no &yubikey in .sops.yaml"; exit 1; }
  missing=$(find secrets -name '*.yaml' -exec grep -LF "$key" {} +)
  test -z "$missing" || { echo "not encrypted for the YubiKey:"; echo "$missing"; exit 1; }

deploy:
  {{colmena}} apply --parallel 1

deploy-on hostname:
  {{colmena}} apply --on {{hostname}} --parallel 1

deploy-stateless:
  {{colmena}} apply --on @stateless --parallel 1

[confirm("Deploy to the stateful hosts?")]
deploy-stateful:
  {{colmena}} apply --on @stateful --parallel 1

build:
  {{colmena}} build --parallel 1

build-on hostname:
  {{colmena}} build --on {{hostname}} --parallel 1

update:
  nix flake update

update-keys:
  sops updatekeys secrets/*.yaml secrets/shared/*.yaml

# Copy a database from its host's local PostgreSQL into the empty one on pgdb.
# Stops the app; set localDatabase = false for the host and deploy afterwards.
[confirm("Stop the app and copy its database to pgdb?")]
migrate-db host db:
  #!/usr/bin/env bash
  set -euo pipefail
  dump=/var/lib/postgresql/migrate-{{db}}.dump
  tables=$(ssh root@pgdb "sudo -u postgres psql -d {{db}} -Atc \"select count(*) from pg_tables where schemaname = 'public'\"")
  [ "$tables" = 0 ] || { echo "{{db}} on pgdb is not empty"; exit 1; }
  ssh root@{{host}} "systemctl stop arion-{{db}}.service 'backup-{{db}}-*.timer'"
  ssh root@{{host}} "sudo -u postgres pg_dump -Fc -d {{db}} -f $dump"
  ssh root@{{host}} "cat $dump" | ssh root@pgdb "install -o postgres -m 0600 /dev/stdin $dump"
  ssh root@pgdb "sudo -u postgres PGOPTIONS='-c maintenance_work_mem=1GB' pg_restore -j 3 --no-owner --no-acl --role={{db}} -d {{db}} $dump && sudo -u postgres psql -d {{db}} -c ANALYZE && rm $dump"
  ssh root@pgdb "systemctl start pgbackrest-default-full.service"
  echo "Copied; the dump stays on {{host}} at $dump"
