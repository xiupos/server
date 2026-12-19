{ pkgs, ... }:
let
  nodeExporterFull = pkgs.fetchurl {
    name = "node-exporter-full.json";
    url = "https://grafana.com/api/dashboards/1860/revisions/46/download";
    hash = "sha256-5Y3cXcU11MkB+U2pZIvD49Wue2946Y4YW86LKJlhzqM=";
  };
in {
  services.grafana.provision.dashboards.settings.providers = [{
    name = "grafana.com";
    orgId = 1;
    type = "file";
    options.path = pkgs.linkFarm "grafana-com-dashboards" [
      { name = "node-exporter-full.json"; path = nodeExporterFull; }
    ];
  }];
}
