{ pkgs, ... }: {
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    enableTCPIP = true;
    initdbArgs = [ "--locale-provider=builtin" "--builtin-locale=C.UTF-8" ];
    authentication = pkgs.lib.mkForce ''
      local all all trust
      host  all all 127.0.0.1/32 trust
      host  all all ::1/128 trust
    '';
    settings = {
      shared_buffers = "2GB";
      max_wal_size = "4GB";
      wal_compression = "zstd";
      checkpoint_timeout = "15min";
    };
  };
}
