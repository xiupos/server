# Proxmox LXC only; services must not depend on it
{ ... }: {
  boot.isContainer = true;
  nix.settings.sandbox = false;

  # Disable debugfs mount
  systemd.mounts = [{
    where = "/sys/kernel/debug";
    enable = false;
  }];
}
