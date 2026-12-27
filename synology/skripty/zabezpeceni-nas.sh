#!/bin/sh
# 🔒 Zabezpečení NASu (27. 12. 2026): práva v databázi, brzda na hádání hesel, bezpečnostní hlavičky, spolehlivější záloha.
# Spouští se na NASu přes SSH jako root:  sudo sh zabezpeceni-nas.sh   (lze opakovaně)
# Data nemaže. Nejdřív udělá zálohu; když by web po změně neběžel, vrátí původní nastavení sám.
set -e
VER=${1:-main}
K=${KOSIK:-/volume1/docker/kosik}; S=${SUPA:-/volume1/docker/supabase}
Z=${ZDROJ:-https://raw.githubusercontent.com/rikse2/nakupni-kosik/$VER/synology}
W=${WEB:-http://127.0.0.1:8091}
T=$(mktemp -d /tmp/kosik-zab.XXXXXX); trap 'rm -rf "$T"' EXIT
D=$(date +%Y%m%d-%H%M%S)

echo "1/5 Stahuju soubory ..."
for f in sql/zabezpeceni.sql web/nginx.conf skripty/zaloha-db.sh skripty/aktualizace-webu.sh functions/admin-users/index.ts; do
  mkdir -p "$T/$(dirname "$f")"; curl -fsSL "$Z/$f" -o "$T/$f"
done

echo "2/5 Záloha databáze ..."
sh "$T/skripty/zaloha-db.sh"

echo "3/5 Práva v databázi ..."
docker exec -i supabase-db psql -v ON_ERROR_STOP=1 -P pager=off -U supabase_admin -d postgres < "$T/sql/zabezpeceni.sql" > "$T/vypis.txt" 2>&1 || {
  cat "$T/vypis.txt"; echo "CHYBA v databázi, nic se nezměnilo. Pošli tenhle výpis."; exit 1; }

echo "4/5 Web (nginx) ..."
cp "$K/web/nginx.conf" "$K/web/nginx.conf.puvodni-$D"
zpet() { echo "CHYBA: $1. Vracím původní nastavení webu."; cat "$K/web/nginx.conf.puvodni-$D" > "$K/web/nginx.conf"; docker restart kosik-web >/dev/null; exit 1; }
cat "$T/web/nginx.conf" > "$K/web/nginx.conf"
docker restart kosik-web >/dev/null || zpet "web nenaběhl"
ok=0; for i in 1 2 3 4 5 6 7 8 9 10; do sleep "${CEKEJ:-2}"; curl -fs -o /dev/null "$W/" && { ok=1; break; }; done
[ $ok = 1 ] || zpet "stránka neodpovídá"
A=$(sed -n "s/.*key:'\([^']*\)'.*/\1/p" "$K/aplikace/config.js" | tail -n 1)
c=$(curl -s -o /dev/null -w '%{http_code}' -H "apikey: $A" "$W/auth/v1/settings")
[ "$c" = 200 ] || zpet "přihlašovací server neodpovídá ($c)"

echo "5/5 Skripty a správa účtů ..."
cp "$T/skripty/zaloha-db.sh" "$T/skripty/aktualizace-webu.sh" "$K/skripty/"
if [ -d "$S/volumes/functions/admin-users" ]; then
  cp "$T/functions/admin-users/index.ts" "$S/volumes/functions/admin-users/index.ts"
  docker restart supabase-edge-functions >/dev/null
fi

cat "$T/vypis.txt"
c=$(curl -s -o /dev/null -w '%{http_code}' -X POST -H "apikey: $A" -H 'Content-Type: application/json' -d '{}' "$W/rest/v1/rpc/push_cfg")
if [ "$c" = 401 ] || [ "$c" = 403 ] || [ "$c" = 404 ]; then echo "✓ HOTOVO: klíč k oznámením už zvenku přečíst nejde."; else echo "POZOR: kontrola klíče vrátila $c, pošli výpis."; exit 1; fi
