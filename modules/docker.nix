{ ... }: {
  # Docker
  virtualisation.docker = {
    enable = true;

    autoPrune = {
      enable = true;
      dates = "weekly";
    };
  };

  # Arion
  virtualisation.arion.backend = "docker";
}
