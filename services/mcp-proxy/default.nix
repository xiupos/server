{ config, lib, pkgs, inputs, nodes, ... }:
let
  externalUrl = "https://mcp.xiupos.net";
  allowedUsers = [ "xiupos" ];
  venv = name: let
    workspace = inputs.uv2nix.lib.workspace.loadWorkspace { workspaceRoot = inputs.${name}; };
    python = (pkgs.callPackage inputs.pyproject-nix.build.packages { python = pkgs.python3; }).overrideScope
      (lib.composeManyExtensions [
        inputs.pyproject-build-systems.overlays.default
        (workspace.mkPyprojectOverlay { sourcePreference = "wheel"; })
      ]);
  in "${python.mkVirtualEnv "${name}-env" workspace.deps.default}/bin/${name}";

  mcp-auth-proxy = pkgs.runCommand "mcp-auth-proxy" { } ''
    install -Dm755 ${inputs.mcp-auth-proxy} $out/bin/mcp-auth-proxy
  '';
  secret = name: config.sops.placeholder.${name};

  # At /servers/<name>/mcp
  servers = pkgs.writeText "mcp-servers.json" (builtins.toJSON {
    mcpServers = {
      arxiv-latex = {
        command = venv "arxiv-latex-mcp";
        env.ARXIV_LATEX_MCP_CACHE_DIR = "/var/cache/mcp-proxy/arxiv-latex";
      };
      inspirehep.command = venv "inspirehep-mcp";
      grafana = {
        command = lib.getExe pkgs.mcp-grafana;
        # Anonymous users are Editors
        args = [ "--disable-write" "--usage-stats=disabled" ];
        env.GRAFANA_URL = nodes.monitor.config.services.grafana.settings.server.root_url;
      };
    };
  });

  sandbox = {
    CapabilityBoundingSet = "";
    LockPersonality = true;
    PrivateDevices = true;
    ProcSubset = "pid";
    ProtectClock = true;
    ProtectControlGroups = true;
    ProtectHostname = true;
    ProtectKernelLogs = true;
    ProtectKernelModules = true;
    ProtectKernelTunables = true;
    ProtectProc = "invisible";
    RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
    RestrictNamespaces = true;
    RestrictRealtime = true;
    SystemCallArchitectures = "native";
    SystemCallFilter = [ "@system-service" "~@privileged" "~@resources" ];
    UMask = "0077";
  };
in {
  systemd.services.mcp-proxy = {
    description = "MCP proxy";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = sandbox // {
      # Any failing server stops all
      ExecStart = "${lib.getExe pkgs.mcp-proxy} --host 127.0.0.1 --port 8000 --named-server-config ${servers}";
      DynamicUser = true;
      CacheDirectory = "mcp-proxy";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };

  systemd.services.mcp-auth-proxy = {
    description = "MCP OAuth proxy";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    environment = {
      EXTERNAL_URL = externalUrl;
      LISTEN = "127.0.0.1:8080";
      NO_AUTO_TLS = "true";
      # Disposable
      DATA_PATH = "/var/lib/mcp-auth-proxy";
      GITHUB_ALLOWED_USERS = lib.concatStringsSep "," allowedUsers;
    };
    serviceConfig = sandbox // {
      ExecStart = "${mcp-auth-proxy}/bin/mcp-auth-proxy http://127.0.0.1:8000";
      EnvironmentFile = config.sops.templates."mcp-auth-proxy.env".path;
      DynamicUser = true;
      StateDirectory = "mcp-auth-proxy";
      # Graceful only on SIGINT
      KillSignal = "SIGINT";
      MemoryDenyWriteExecute = true;
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };

  sops.secrets = {
    "github/client_id" = { };
    "github/client_secret" = { };
  };

  sops.templates."mcp-auth-proxy.env" = {
    content = ''
      GITHUB_CLIENT_ID=${secret "github/client_id"}
      GITHUB_CLIENT_SECRET=${secret "github/client_secret"}
    '';
    restartUnits = [ "mcp-auth-proxy.service" ];
  };

  # Empty allows anyone
  assertions = [{
    assertion = allowedUsers != [ ];
    message = "allowedUsers is empty";
  }];

  monitoring.endpoints = [{ name = "mcp"; url = "${externalUrl}/healthz"; }];
}
