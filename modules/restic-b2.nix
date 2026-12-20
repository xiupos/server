{ config, lib, ... }:
let
  cfg = config.resticB2;
  secret = name: config.sops.placeholder.${name};
in {
  options.resticB2 = {
    repository = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Repository folder in the host's B2 bucket.";
    };
    settings = lib.mkOption {
      type = lib.types.attrs;
      readOnly = true;
      description = "Shared settings for a services.restic.backups entry.";
    };
  };

  config = lib.mkIf (cfg.repository != null) {
    sops.secrets = {
      "b2/key_id" = { };
      "b2/application_key" = { };
      "b2/bucket" = { };
      "restic/password" = { };
    };

    sops.templates = {
      "restic-b2.env".content = ''
        B2_ACCOUNT_ID=${secret "b2/key_id"}
        B2_ACCOUNT_KEY=${secret "b2/application_key"}
      '';
      "restic-b2.repo".content = "b2:${secret "b2/bucket"}:${cfg.repository}";
    };

    resticB2.settings = {
      initialize = true;
      repositoryFile = config.sops.templates."restic-b2.repo".path;
      environmentFile = config.sops.templates."restic-b2.env".path;
      passwordFile = config.sops.secrets."restic/password".path;
      pruneOpts = [ "--keep-daily 7" "--keep-weekly 4" "--keep-monthly 3" ];
      runCheck = true;
    };
  };
}
