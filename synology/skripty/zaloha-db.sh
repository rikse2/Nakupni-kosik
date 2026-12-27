#!/bin/sh
# Noční záloha databáze (Plánovač úloh v DSM, uživatel root):  sh /volume1/docker/kosik/skripty/zaloha-db.sh
# Ukládá do /volume1/docker/kosik/zalohy, drží posledních 30 záloh. Složku pak zálohuj Hyper Backupem mimo NAS.
# Staré zálohy maže, až když je nová celá: nepovedené noci tak nikdy nevytlačí dobré zálohy.
set -e
umask 077   # v záloze jsou i hesla (otisky), číst ji smí jen root
D=${ZALOHY:-/volume1/docker/kosik/zalohy}; mkdir -p "$D"
F="$D/kosik-$(date +%Y%m%d-%H%M).sql"
trap 'rm -f "$F.cast"' EXIT
docker exec supabase-db pg_dumpall -U supabase_admin --clean --if-exists > "$F.cast" || { echo "CHYBA: záloha se nepovedla, staré zálohy zůstaly."; exit 1; }
tail -n 12 "$F.cast" | grep -q "PostgreSQL database cluster dump complete" || { echo "CHYBA: záloha není celá, staré zálohy zůstaly."; exit 1; }
gzip -c "$F.cast" > "$F.gz.cast" && mv "$F.gz.cast" "$F.gz"
chmod 600 "$D"/kosik-*.sql.gz
ls -1t "$D"/kosik-*.sql.gz | tail -n +31 | while read -r s; do rm -f "$s"; done
echo "Záloha: $F.gz"
