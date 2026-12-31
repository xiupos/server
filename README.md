# Server

```bash
just deploy-on <host>
just deploy-stateless
just deploy-stateful
```

## LXC

- Network: DHCP (IPv4, IPv6), DNS `1.1.1.1`
- Device passthrough: `/dev/net/tun`

`/etc/pve/lxc/<id>.conf`:

```
lxc.apparmor.profile: unconfined
lxc.mount.entry: /dev/null sys/module/apparmor/parameters/enabled none bind 0 0
```

In the LXC:

```bash
passwd
ln -sfn /nix/var/nix/profiles/system/init /sbin/init
ln -sfn /nix/var/nix/profiles/system/init /init
```

After the first deploy: `tailscale up`, then set ACL tags and disable key expiry.

## Host key

```bash
mkdir -p /var/lib/sops-nix
# sops: no post-quantum keys
age-keygen -pq=false -o /var/lib/sops-nix/key.txt
```

Add the public key to `.sops.yaml`.

## Restore

- Misskey, PDS: new [LXC](#lxc) (delete the old Tailscale node)
- pgdb: pgBackRest (R2) or restic (B2)
- Matrix: new [LXC](#lxc), then restic (B2)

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
# Until f
sudo -u postgres psql -h /tmp -p 5433 -Atc 'select pg_is_in_recovery()'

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
restic-pgdb dump latest /var/backup/postgresql/all.sql > /tmp/all.sql

# On the app host
# !!! DANGER !!!
systemctl staXt arion-misskey-mk-main
```

### Matrix

```bash
systemctl stop tuwunel
restic-matrix snapshots
rm -rf /var/lib/private/tuwunel
restic-matrix restore latest --path /var/lib/private/tuwunel --target /
systemctl start tuwunel

# Media, with an `r2` rclone remote
restic-matrix restore latest --path /var/cache/matrix-media --target /tmp/media
rclone copy /tmp/media/var/cache/matrix-media r2:tuwunel-matrix
```

### Knot

```bash
systemctl stop knot-rs
restic-knot snapshots
rm -rf /var/lib/knot
restic-knot restore latest --target /
systemctl start knot-rs
```

## Secrets recovery

Without the local age key, use the YubiKey (`age-plugin-yubikey` from mise):

```bash
age-plugin-yubikey --identity > /tmp/yk.txt
# add it to .sops.yaml, then
SOPS_AGE_KEY_FILE=/tmp/yk.txt sops updatekeys secrets/*.yaml secrets/shared/*.yaml
```
