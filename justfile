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
