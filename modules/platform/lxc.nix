# Proxmox LXC specifics; service modules must not depend on these
{ ... }: {
  boot.isContainer = true;
  nix.settings.sandbox = false;

  # Disable debugfs mount
  systemd.mounts = [{
    where = "/sys/kernel/debug";
    enable = false;
  }];
}
