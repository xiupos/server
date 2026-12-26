{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    colmena.url = "github:nix-community/colmena";
    arion = { url = "github:hercules-ci/arion"; inputs.nixpkgs.follows = "nixpkgs"; };
    sops-nix = { url = "github:Mic92/sops-nix"; inputs.nixpkgs.follows = "nixpkgs"; };
    tangled = { url = "git+https://tangled.org/did:plc:j5hmlfdrwkvtxm7cjmu7j2is"; inputs.nixpkgs.follows = "nixpkgs"; };
  };

  outputs = { nixpkgs, colmena, arion, sops-nix, tangled, ... }:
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
        specialArgs = { inherit arion sops-nix tangled; };
      };

      defaults = { sops-nix, ... }: {
        imports = [
          sops-nix.nixosModules.sops
          ./modules/common.nix
          ./modules/databases.nix
          ./modules/restic-b2.nix
          ./modules/monitoring.nix
        ];
      };

      monitor = lxc "stateless" "monitor";
      misskey-test = lxc "stateless" "misskey-test";
      misskey-main = lxc "stateless" "misskey-main";
      sentinel = lxc "stateless" "sentinel";
      pds = lxc "stateless" "pds";

      pgdb = lxc "stateful" "pgdb";
      matrix = lxc "stateful" "matrix";
      knot = lxc "stateful" "knot";
    };
  };
}
