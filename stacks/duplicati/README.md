# Duplicati — Sentinel

Official multi-arch Duplicati image for daily Docker and weekly system backups on Sentinel. Data stays on the host NVMe; encrypted backup volumes go to the mounted microSD.

This is a Sentinel-specific template, not a generic discovery/backup tool. The staging script uses the current service paths and seven known SQLite databases. Review them before deployment or after any service changes. Homarr and Portainer are preserved as old stopped application data, not deployed by this template.

## Host preparation

Confirm the SD is mounted on the expected device/UUID and has free space (do not create the backup directory on an unmounted NVMe path). Preserve existing data when upgrading.

```bash
findmnt /mnt/sentinel-sd
df -h /mnt/sentinel-sd
sudo apt install sqlite3 rsync
sudo mkdir -p /opt/docker/duplicati/data /opt/docker/duplicati/staging
mountpoint -q /mnt/sentinel-sd && sudo mkdir -p /mnt/sentinel-sd/backups/duplicati/{docker,system}
mountpoint -q /mnt/sentinel-sd && sudo touch /mnt/sentinel-sd/backups/duplicati/.sentinel-sd
```

If sharing backup files via Samba, set appropriate permissions for the intended local user. Keep the SD destination separate from the NVMe and avoid exposing SMB or the Duplicati panel publicly.

## Deploy in Dockhand

Select Duplicati from the catalog or create a stack using [compose.yaml](compose.yaml). Set the host LAN bind IP and permitted DNS names for local access (default loopback). Fill in the required Web UI password and settings encryption key; generate a random key with `openssl rand -hex 32`. Save both securely, including the key used by an existing installation. Do not commit `.env` or private job exports. [Example environment](.env.example).

Before starting any job, verify that `/backups` is on the SD while `/data` and `/staging` are on the NVMe:

```bash
sudo docker exec duplicati df -h /backups /data /staging
```

The long-form bind mount disables automatic source-folder creation for the SD destination. Pre-job checks below provide an additional guard against the wrong destination.

## Install the host-side scripts

From this stack directory on Sentinel, with no Duplicati backup running:

```bash
sudo install -m 750 scripts/sentinel-backup.sh /opt/docker/duplicati/sentinel-backup.sh
sudo install -m 755 scripts/check-sd.sh /opt/docker/duplicati/data/check-sd.sh
sudo install -m 755 scripts/check-system-sd.sh /opt/docker/duplicati/data/check-system-sd.sh
sudo install -m 644 scripts/sentinel-backup.service /etc/systemd/system/
sudo install -m 644 scripts/sentinel-backup.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl start sentinel-backup.service
sudo journalctl -u sentinel-backup.service -n 40 --no-pager
sudo docker exec duplicati /data/check-sd.sh
sudo docker exec duplicati /data/check-system-sd.sh
```

The staging script runs on the host, without mounting the Docker socket inside Duplicati. It copies non-database files, uses SQLite online backup and integrity checks for each known database, and exports Samba registry configuration, package inventory and backup scripts. Stopped Portainer uses BoltDB and is copied only while stopped; its original data is not removed. The preparation keeps the current generation and one previous recognized staging generation. It is not a globally atomic application or filesystem snapshot. Keep secrets in the encrypted backup; Samba password hashes are not exported by the system inventory.

## Configure jobs

Create each source as a separate path in Duplicati. Use AES-256 encryption with backup passphrases saved separately from the settings encryption key, 50 MB volumes and smart retention. Never use the same destination directory for multiple jobs.

| Job | Source paths | Destination | Required pre-operation script | Schedule (local Canary Islands time) |
| --- | --- | --- | --- | --- |
| Sentinel - Docker | `/staging/current/docker/`, `/staging/current/dockhand/` | `/backups/docker` | `/data/check-sd.sh` | Daily 04:00 |
| Sentinel - System | `/source/system/`, `/source/firmware/`, `/staging/current/system-meta/` | `/backups/system` | `/data/check-system-sd.sh` | Sunday 05:00 |

Add the advanced option `run-script-before-required` separately to each job. The scripts reject absent SD markers or a destination on the same filesystem as NVMe data. Docker staging must be no more than 90 minutes old; System metadata no more than two hours old. Restores do not require fresh staging. Do not schedule jobs until manual backups and isolated restores succeed.

Enable the daily staging timer (03:45 Atlantic/Canary) after a successful manual preparation:

```bash
sudo systemctl enable --now sentinel-backup.timer
systemctl list-timers sentinel-backup.timer
```

Check Duplicati's next-run times and match the time zone with the timer. These are separate schedules; if preparation fails or is late, the required pre-job checks reject stale staging. Do not manually refresh staging while a backup is reading it. Review job reports and timer logs after the first scheduled runs. If desired, export Duplicati job definitions to a separate private, encrypted recovery location. This is a configuration/data backup, not a bootable NVMe image or an independent off-host copy. Keep a second copy on another device.

## Verification

A manual Docker backup and individual SQLite integrity checks were confirmed on Sentinel. Catalog import, final restore reports and first unattended runs have not been independently verified. Do not redeploy an existing working stack solely to import this template; compare paths and private settings first.
