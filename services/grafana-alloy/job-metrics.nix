{ config, lib, pkgs, ... }:
let
  dir = config.monitoring.jobMetricsDir;
  jobs = config.monitoring.jobs;

  record = unit: maxAge: pkgs.writeShellScript "job-metric-${unit}" ''
    f=${dir}/${unit}.prom
    ${pkgs.coreutils}/bin/cat > "$f.tmp" <<METRICS
    job_last_success_timestamp_seconds{unit="${unit}"} $(${pkgs.coreutils}/bin/date +%s)
    job_max_age_seconds{unit="${unit}"} ${toString maxAge}
    METRICS
    ${pkgs.coreutils}/bin/mv "$f.tmp" "$f"
  '';
in {
  options.monitoring = {
    jobMetricsDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/job-metrics";
      readOnly = true;
    };
    jobs = lib.mkOption {
      type = lib.types.attrsOf lib.types.ints.positive;
      default = { };
      description = "Services to watch, mapped to the seconds allowed between successes.";
    };
  };

  config = {
    systemd.tmpfiles.rules = [ "d ${dir} 0755 root root -" ];

    # "+" runs it as root whatever User= the job has
    systemd.services = lib.mapAttrs (unit: maxAge: {
      serviceConfig.ExecStartPost = [ "+${record unit maxAge}" ];
    }) jobs;

    # A removed job would otherwise stay stale forever
    system.activationScripts.job-metrics = ''
      for f in ${dir}/*.prom; do
        [ -e "$f" ] || continue
        case "$(basename "$f" .prom)" in
          ${lib.concatStringsSep "|" (lib.attrNames jobs ++ [ "''" ])}) ;;
          *) rm -f "$f" ;;
        esac
      done
    '';
  };
}
