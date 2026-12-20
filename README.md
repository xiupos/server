# Server

```bash
just deploy-on [host name]
# or
nix run github:zhaofengli/colmena -- apply --on [host name]
```

Hosts are split into layers (`hosts/stateless/`, `hosts/stateful/`), tagged in `flake.nix`.

- `just deploy-stateless`: hosts rebuilt from this repo, no backups
- `just deploy-stateful`: hosts holding data; asks for confirmation

## LXC

- Network: IPv4, IPv6 -> DHCP
- DNS Servers: `1.1.1.1`

Before launching

- Resources → Add → Device Passthrough: `/dev/net/tun` (for Tailscale)

`/etc/pve/lxc/[CT ID].conf` on Proxmox

```
lxc.apparmor.profile: unconfined
lxc.mount.entry: /dev/null sys/module/apparmor/parameters/enabled none bind 0 0
```

Login to LXC via SSH

```bash
passwd # set password

ln -sfn /nix/var/nix/profiles/system/init /sbin/init
ln -sfn /nix/var/nix/profiles/system/init /init
```

After first deploy

```bash
tailscale up --ssh
# Set ACL tags and disable key expiry
```

## Common

```bash
# create age key if need
mkdir -p /var/lib/sops-nix
age-keygen -pq=false -o /var/lib/sops-nix/key.txt # age 1.4 defaults to post-quantum keys; sops support unverified
# add pub key to .sops.yaml
```

## Restore

Misskey hosts: rebuild as in [LXC](#lxc), after deleting the old Tailscale node.
Databases: pgBackRest (R2) or restic (B2) on pgdb.

```bash
# On the app host
systemctl stop arion-misskey-mk-main

# On pgdb
sudo -u pgbackrest pgbackrest --stanza=default info

# One database, via a side cluster
# After DROP DATABASE: --type=lsn --target-exclusive at the drop (pg_waldump)
d=/var/lib/pgbackrest-dr
install -d -o postgres -g postgres -m 700 $d
sudo -u postgres pgbackrest --stanza=default --pg1-path=$d restore \
  --db-include=misskey-mk-main --archive-mode=off \
  --type=time --target="2026-12-20 00:00:00+09" --target-action=promote

# Before the side cluster starts: RemoveIPC breaks it
sudo -u postgres psql -c 'DROP DATABASE IF EXISTS "misskey-mk-main" WITH (FORCE)'
systemctl restart postgresql-setup.service

sudo -u postgres pg_ctl -D $d -l /tmp/pg-dr.log -w \
  -o "-p 5433 -c listen_addresses= -c unix_socket_directories=/tmp -c archive_mode=off" start
sudo -u postgres psql -h /tmp -p 5433 -Atc 'select pg_is_in_recovery()' # until f

sudo -u postgres pg_dump -h /tmp -p 5433 -Fc -d misskey-mk-main \
  | sudo -u postgres pg_restore -d misskey-mk-main --no-owner --no-acl --role=misskey-mk-main
sudo -u postgres psql -d misskey-mk-main -c ANALYZE -c 'SELECT count(*) FROM note'
sudo -u postgres pg_ctl -D $d -m fast stop && rm -rf $d

# Whole cluster
systemctl stop postgresql
sudo -u postgres pgbackrest --stanza=default --delta restore
systemctl start postgresql

# restic
restic-pgdb snapshots
restic-pgdb dump latest /var/backup/postgresql/all.sql.zstd | zstd -d > /tmp/all.sql

# On the app host
# !!! DANGER !!!
systemctl staXt arion-misskey-mk-main
```

Matrix host: rebuild as in [LXC](#lxc), then restore restic (B2) over the empty server of the first deploy.

```bash
systemctl stop tuwunel
restic-matrix snapshots
rm -rf /var/lib/private/tuwunel
restic-matrix restore latest --target /
systemctl start tuwunel
```

## Secrets recovery

Without local age key, use the YubiKey (`age-plugin-yubikey` from mise):

```bash
age-plugin-yubikey --identity > /tmp/yk.txt
# add the new key to .sops.yaml, then
SOPS_AGE_KEY_FILE=/tmp/yk.txt sops updatekeys secrets/*.yaml secrets/shared/*.yaml
```
