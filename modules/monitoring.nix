{ lib, ... }: {
  options.monitoring.endpoints = lib.mkOption {
    type = lib.types.listOf (lib.types.submodule {
      options = {
        name = lib.mkOption { type = lib.types.str; };
        url = lib.mkOption { type = lib.types.str; };
        conditions = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Gatus conditions besides `[STATUS] == 200`.";
        };
      };
    });
    default = [ ];
    description = "URLs this host serves, watched from outside by Gatus.";
  };
}
