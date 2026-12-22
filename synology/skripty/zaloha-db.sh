#!/bin/sh
# Noční záloha databáze (Plánovač úloh v DSM, uživatel root):  sh /volume1/docker/kosik/skripty/zaloha-db.sh
# Ukládá do /volume1/docker/kosik/zalohy, drží posledních 30 záloh. Složku pak zálohuj Hyper Backupem mimo NAS.
set -e
D=/volume1/docker/kosik/zalohy; mkdir -p "$D"
F="$D/kosik-$(date +%Y%m%d-%H%M).sql.gz"
docker exec supabase-db pg_dumpall -U supabase_admin --clean --if-exists | gzip > "$F"
ls -1t "$D"/kosik-*.sql.gz | tail -n +31 | xargs -r rm -f
echo "Záloha: $F"
