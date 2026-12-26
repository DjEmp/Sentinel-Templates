#!/bin/sh
# Required Duplicati pre-operation check (executed inside the container).
fail() {
    echo "LOG:ERROR $1"
    exit 5
}

[ -f /backups/.sentinel-sd ] || fail 'Sentinel microSD marker missing'
backup_dev=$(stat -c %d /backups) || fail 'Cannot identify backup device'
data_dev=$(stat -c %d /data) || fail 'Cannot identify NVMe data device'
[ "$backup_dev" != "$data_dev" ] || fail 'Backup destination is on the NVMe'

# Restoring or verifying old backups must not depend on fresh staging.
case "${DUPLICATI__OPERATIONNAME:-Backup}" in
    Backup|backup)
        [ -d /backups/docker ] || fail 'Docker backup destination missing'
        [ -d /staging/current/docker ] || fail 'Docker staging missing'
        [ -d /staging/current/dockhand ] || fail 'Dockhand staging missing'
        stamp=$(cat /staging/current/.snapshot-ready) || fail 'Staging marker missing'
        case "$stamp" in
            ''|*[!0-9]*) fail 'Invalid staging timestamp' ;;
        esac
        now=$(date +%s) || fail 'Cannot obtain current date'
        age=$((now - stamp))
        [ "$age" -ge 0 ] && [ "$age" -le 5400 ] || fail 'Staging older than 90 minutes or clock incorrect'
        echo 'LOG:INFO Fresh Docker staging and microSD verified'
        ;;
    *) echo 'LOG:INFO microSD verified for non-backup operation' ;;
esac
exit 0
