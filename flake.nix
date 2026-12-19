{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    colmena.url = "github:nix-community/colmena";
    arion = { url = "github:hercules-ci/arion"; inputs.nixpkgs.follows = "nixpkgs"; };
    sops-nix = { url = "github:Mic92/sops-nix"; inputs.nixpkgs.follows = "nixpkgs"; };
  };

  outputs = { nixpkgs, colmena, arion, sops-nix, ... }:
  let
    lxc = layer: name: { ... }: {
      deployment.targetHost = name;
      deployment.tags = [ layer ];
      sops.defaultSopsFile = ./secrets/${name}.yaml;
      imports = [ ./modules/platform/lxc.nix ./hosts/${layer}/${name}.nix ];
    };
  in {
    colmenaHive = colmena.lib.makeHive {
      meta = {
        nixpkgs = import nixpkgs { system = "x86_64-linux"; };
        specialArgs = { inherit arion sops-nix; };
      };

      defaults = { sops-nix, ... }: {
        imports = [
          sops-nix.nixosModules.sops
          ./modules/common.nix
          ./modules/databases.nix
        ];
      };

      # Stateless: rebuilt from this repo, no backups
      monitor = lxc "stateless" "monitor";

      # Stateful: backed up and deployed with care
      pgdb = lxc "stateful" "pgdb";
      # Stateless once their PostgreSQL moves to pgdb
      misskey-test = lxc "stateful" "misskey-test";
      misskey-main = lxc "stateful" "misskey-main";
    };
  };
}
