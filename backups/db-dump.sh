#!/bin/bash
set -euo pipefail

DEST="/var/backups/mysql"
KEEP_DAYS=7
STAMP=$(date +%F_%H%M)
FILE="$DEST/acore-$STAMP.sql.gz"

# delete half written file on failure
trap 'rm -f "$FILE"' ERR

mkdir -p "$DEST"

# --single-transaction - consistent snapshot without locking the game
mysqldump --defaults-extra-file=/root/.my.cnf \
  --single-transaction --no-tablespaces --routines --triggers \
  --databases acore_auth acore_characters acore_world \
  | gzip > "$FILE"

# check if gzip is valid
gzip -t "$FILE"

# real dump should be bigger than 10mb 
SIZE=$(stat -c %s "$FILE")
if [ "$SIZE" -lt 10000000 ]; then
    echo "Dump is only $SIZE bytes - looks incomplete, failing"
    rm -f "$FILE"
    exit 1
fi

# Delete dumps older than KEEP_DAYS
find "$DEST" -name 'acore-*.sql.gz' -mtime +"$KEEP_DAYS" -delete

echo "db-dump finished OK: $FILE ($SIZE bytes)"