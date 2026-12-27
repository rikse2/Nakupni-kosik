#!/bin/sh
# Převod databáze Nákupního košíku ze Supabase cloudu do Supabase na Synology.
# Spouští se na NASu přes SSH jako root:  sudo sh prevod-dat.sh 'RETEZEC' [znovu]
#   RETEZEC = připojovací řetězec "Session pooler" z cloudu (tlačítko Connect), s heslem databáze.
#   bez "znovu": první převod (schéma + data). S "znovu": jen přehraje data (ostrý převod před přepnutím).
# Cloud se jen čte, nic se v něm nemění.
set -e
SRC="$1"; MODE="$2"
[ -n "$SRC" ] || { echo "Chybí připojovací řetězec. Použití: sudo sh prevod-dat.sh 'postgresql://...' [znovu]"; exit 1; }
HERE=$(cd "$(dirname "$0")/.." && pwd)
OUT="$HERE/zalohy/prevod-$(date +%Y%m%d-%H%M)"; mkdir -p "$OUT"
DUMP="docker run --rm -v $OUT:/out postgres:17 pg_dump"
ADM="docker exec -i supabase-db psql -v ON_ERROR_STOP=1 -U supabase_admin -d postgres"

echo "1/4 Stahuju z cloudu do $OUT ..."
$DUMP "$SRC" --schema=public --schema-only --no-owner --no-comments -f /out/1-schema.sql
sed -i "/^CREATE SCHEMA public;/d" "$OUT/1-schema.sql"   # schéma public na NASu už existuje
$DUMP "$SRC" --data-only --table=auth.users --table=auth.identities -f /out/2-auth.sql
$DUMP "$SRC" --data-only --schema=public -f /out/3-data.sql

if [ "$MODE" != "znovu" ]; then
  if echo "select 1 from public.profiles limit 1" | $ADM -tA >/dev/null 2>&1; then
    echo "Tabulky už na NASu existují. Pro nové nahrání dat spusť skript s parametrem: znovu"; exit 1
  fi
  echo "2/4 Zakládám tabulky, pravidla a funkce ..."
  $ADM -1 < "$OUT/1-schema.sql"
  $ADM < "$HERE/sql/nas-vlastnik.sql"
else
  echo "2/4 Mažu stará data na NASu (jen na NASu) ..."
  echo "do \$\$ declare r record; begin for r in select tablename from pg_tables where schemaname='public' loop execute format('truncate table public.%I cascade', r.tablename); end loop; end \$\$; delete from auth.identities; delete from auth.users;" | $ADM -1
fi

echo "3/4 Nahrávám účty a data ..."
( echo "SET session_replication_role = replica;"; cat "$OUT/2-auth.sql" "$OUT/3-data.sql" ) | $ADM -1

echo "4/4 Trigger, realtime, cron, tajné klíče ..."
$ADM < "$HERE/sql/nas-po-prevodu.sql"
$ADM < "$HERE/sql/zabezpeceni.sql"
if grep -q "'VLOZ_" "$HERE/sql/nas-tajemstvi.sql"; then
  echo "POZOR: sql/nas-tajemstvi.sql ještě nemá vyplněné hodnoty, připomínky zatím nepůjdou."
else
  $ADM < "$HERE/sql/nas-tajemstvi.sql" >/dev/null
fi
echo "Hotovo. Zálohy stažených dat jsou v $OUT"
