#!/bin/sh
# Required pre-operation check for the separate Sentinel - System task.
fail() {
    echo "LOG:ERROR $1"
    exit 5
}

[ -f /backups/.sentinel-sd ] || fail 'Sentinel microSD marker missing'
backup_dev=$(stat -c %d /backups) || fail 'Cannot identify backup device'
data_dev=$(stat -c %d /data) || fail 'Cannot identify NVMe data device'
[ "$backup_dev" != "$data_dev" ] || fail 'Backup destination is on the NVMe'

case "${DUPLICATI__OPERATIONNAME:-Backup}" in
    Backup|backup)
        [ -d /backups/system ] || fail 'System backup destination missing'
        [ -d /source/system ] && [ -d /source/firmware ] || fail 'System source mount missing'
        [ -s /staging/current/system-meta/samba-registry.conf ] || fail 'Samba configuration export missing'
        [ -s /staging/current/system-meta/packages.tsv ] || fail 'Package inventory missing'
        stamp=$(cat /staging/current/.snapshot-ready) || fail 'Staging marker missing'
        case "$stamp" in
            ''|*[!0-9]*) fail 'Invalid staging timestamp' ;;
        esac
        now=$(date +%s) || fail 'Cannot obtain current date'
        age=$((now - stamp))
        [ "$age" -ge 0 ] && [ "$age" -le 7200 ] || fail 'System inventory older than two hours or clock incorrect'
        echo 'LOG:INFO Fresh system inventory and microSD verified'
        ;;
    *) echo 'LOG:INFO microSD verified for non-backup operation' ;;
esac
exit 0
