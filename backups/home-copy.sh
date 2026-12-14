#!/bin/bash
set -euo pipefail

SRC="10.0.0.26:/volume1/thehouse"
MNT="/mnt/nas-home"
DEST="/tank/home-copy"
KEEP=14

# 1. Mount the NAS share read-only (if not already)
mountpoint -q "$MNT" || mount -t nfs -o ro "$SRC" "$MNT"

# 2. Safety check: never sync from an empty source
if [ -z "$(ls -A "$MNT")" ]; then
    echo "Source looks empty - aborting so we don't wipe the copy"
    exit 1
fi

# 3. Copy (make DEST match the NAS)
rsync -a --delete "$MNT/" "$DEST/"

# 4. Freeze tonight's copy
zfs snapshot "tank/home-copy@$(date +%F_%H%M)"

# 5. Keep only the newest $KEEP snapshots
zfs list -H -t snapshot -o name -s creation tank/home-copy \
  | head -n -"$KEEP" | xargs -r -n1 zfs destroy

# 6. Unmount
umount "$MNT"
echo "home-copy finished OK"
