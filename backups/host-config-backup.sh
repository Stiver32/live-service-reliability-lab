#!/bin/bash

set -euo pipefail

MNT="/mnt/pve/nas-backups"
DEST="$MNT/host-config"
KEEP_DAYS=30
STAMP=$(date +%F_%H%M)
FILE="$DEST/camster-config-$STAMP.tar.gz"

# if something fails, delete half-written file 
trap 'rm -f "$FILE"' ERR

# dont write into empty folder if NAS not mounted 
mountpoint -q "$MNT" ||{ echo "NAS not mounted - aborting"; exit 1; }
mkdir -p "$DEST"

tar -czf "$FILE" \
	/etc/network/interfaces* \
	/etc/pve \
	/var/lib/pve-cluster/config.db \
	/etc/hosts /etc/hostname /etc/resolv.conf /etc/fstab \
	/etc/systemd/system/home-copy.* /etc/systemd/system/host-config-backup.* \
	/usr/local/bin/

# check archive actuall reads back 
tar -tzf "$FILE" > /dev/null

find "$DEST" -name 'camster-config-*.tar.gz' -mtime +"$KEEP_DAYS" -delete
echo "host-config-backup finished OK: $FILE"

