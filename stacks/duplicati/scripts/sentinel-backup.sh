#!/usr/bin/env bash
# Sentinel: prepare recovery files on NVMe before Duplicati runs.
set -Eeuo pipefail
umask 077

if (( EUID != 0 )); then
    echo 'ERROR: execute this script with sudo.' >&2
    exit 1
fi

source_root=/opt/docker
stage=/opt/docker/duplicati/staging
install -d -m 700 "$stage"
exec 9>"$stage/.staging.lock"
flock -n 9 || { echo 'ERROR: staging already running.' >&2; exit 1; }

# Portainer uses BoltDB, not SQLite. Only copy it while stopped.
if [[ -e "$source_root/portainer/data/portainer.db" ]]; then
    [[ $(docker inspect --format '{{.State.Running}}' portainer) == false ]] || {
        echo 'ERROR: stop Portainer before staging its BoltDB.' >&2
        exit 1
    }
fi

dbs=(
    'technitium/config/apps/Query Logs (Sqlite)/querylogs.db'
    'homarr/appdata/db/db.sqlite'
    'upsnap/data/data.db'
    'upsnap/data/auxiliary.db'
    'dockhand/data/db/dockhand.db'
    'beszel/data/data.db'
    'beszel/data/auxiliary.db'
)

work=$(mktemp -d "$stage/.work.XXXXXXXX")
cleanup() {
    if [[ -n ${work:-} && $work == "$stage"/.work.* && -d $work ]]; then
        rm -rf -- "$work"
    fi
}
trap cleanup EXIT
mkdir -p "$work/docker" "$work/dockhand" "$work/system-meta"

exclude=(
    '--exclude=/duplicati/'
    '--exclude=/beszel/socket/'
    '--exclude=/technitium/logs/'
)
# Do not copy live SQLite database files or their journal sidecars with rsync.
for rel in "${dbs[@]}"; do
    for suffix in '' '-wal' '-shm' '-journal'; do
        exclude+=("--exclude=/$rel$suffix")
    done
done

echo 'Copying Docker configuration and non-database files...'
rsync -aHAX --no-devices --no-specials "${exclude[@]}" "$source_root/" "$work/docker/"
if [[ -d /opt/dockhand ]]; then
    rsync -aHAX --no-devices --no-specials /opt/dockhand/ "$work/dockhand/"
fi

for rel in "${dbs[@]}"; do
    src="$source_root/$rel"
    dst="$work/docker/$rel"
    [[ -f $src ]] || { echo "ERROR: missing expected DB: $src" >&2; exit 1; }
    mkdir -p "$(dirname "$dst")"
    sqlite3 -batch -bail -readonly "$src" '.timeout 15000' ".backup '$dst'"
    result=$(sqlite3 -batch -bail -readonly "$dst" 'PRAGMA integrity_check;')
    [[ $result == ok ]] || { echo "ERROR: integrity check failed for $rel" >&2; exit 1; }
    chown --reference="$src" "$dst"
    chmod --reference="$src" "$dst"
    printf 'OK: %s\n' "$rel"
done

# Ensure Portainer did not become active while its BoltDB was being copied.
if [[ -e "$source_root/portainer/data/portainer.db" ]]; then
    [[ $(docker inspect --format '{{.State.Running}}' portainer) == false ]] || {
        echo 'ERROR: Portainer is running; discarding unpublished staging.' >&2
        exit 1
    }
fi

# Recovery inventory; no Samba password hashes or container environment values.
echo 'Exporting system recovery metadata...'
net conf list >"$work/system-meta/samba-registry.conf"
dpkg-query -W -f='${binary:Package}\t${Version}\n' >"$work/system-meta/packages.tsv"
apt-mark showmanual >"$work/system-meta/packages-manual.txt"
docker ps -a --format '{{.Names}}\t{{.Image}}\t{{.Status}}' >"$work/system-meta/containers.tsv"
lsblk -o NAME,SIZE,FSTYPE,LABEL,UUID,MOUNTPOINTS >"$work/system-meta/disks.txt"
mkdir -p "$work/system-meta/backup-scripts"
for path in /opt/docker/duplicati/sentinel-backup.sh /opt/docker/duplicati/data/check-sd.sh /opt/docker/duplicati/data/check-system-sd.sh; do
    if [[ -f $path ]]; then
        cp -a -- "$path" "$work/system-meta/backup-scripts/"
    fi
done

date +%s >"$work/.snapshot-ready"
previous=''
if [[ -e "$stage/current" ]]; then
    previous="$stage/previous-$(date +%Y%m%d-%H%M%S)-$$"
    mv -- "$stage/current" "$previous"
fi
if ! mv -- "$work" "$stage/current"; then
    [[ -z $previous ]] || mv -- "$previous" "$stage/current"
    exit 1
fi
work=''
# Keep only the immediately previous staging generation; never touch originals.
# Refuse to remove unrecognised folders (no ready marker or symbolic links).
if [[ -n $previous ]]; then
    for old in "$stage"/previous-*; do
        [[ -d $old && ! -L $old && $old != "$previous" && -f $old/.snapshot-ready ]] || continue
        rm -rf -- "$old"
    done
fi
echo 'Staging completed:'
du -sh "$stage/current"
echo "Path: $stage/current"
[[ -z $previous ]] || echo "Previous staging retained: $previous"
