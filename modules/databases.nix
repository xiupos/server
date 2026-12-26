{ lib, ... }: {
  options.databases = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      options.client = lib.mkOption {
        type = lib.types.str;
        description = "Host that connects to this database on pgdb.";
      };
    });
    default = { };
    description = "Databases on pgdb; each has a same-named role whose password is in secrets/shared/<name>.yaml.";
  };

  config.databases = {
    misskey-mk-main.client = "misskey-main";
    misskey-mk-dev.client = "misskey-test";
    pds.client = "pds";
  };
}
