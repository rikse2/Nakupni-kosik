#!/bin/sh
# Upraví docker-compose.yml Supabase pro NAS, kde běží i jiné aplikace:
#  - Supabase nebude zabírat žádné porty NASu (8000, 5432, 6543); ven vede jen kosik-web na 8091
#  - funkcím přidá proměnné GROQ_API_KEY, OPENAI_API_KEY, VAPID_SUBJECT
#  - opraví ${JWT_JWKS:-{"keys":[]}} na ${JWT_JWKS} (Synology compose)
#  - v .env nastaví COMPOSE_FILE na absolutní cestu (Container Manager jinak hlásí
#    "stat /usr/syno/synoman/webapi/docker-compose.yml: no such file")
# Použití:  sudo sh /volume1/docker/kosik/skripty/upravit-supabase.sh   (lze spustit opakovaně)
set -e
F=/volume1/docker/supabase/docker-compose.yml
[ -f "$F" ] || { echo "Nenalezen $F"; exit 1; }
cp "$F" "$F.puvodni-$(date +%Y%m%d-%H%M%S)"
# Synology chybějící složky pro bind mount nevytváří
S=/volume1/docker/supabase/volumes
mkdir -p "$S/db/data" "$S/storage" "$S/snippets" "$S/functions" /volume1/docker/kosik/aplikace /volume1/docker/kosik/zalohy
ADD=1; grep -q "VAPID_SUBJECT" "$F" && ADD=0
awk -v add=$ADD '
  /^    ports:[ \t]*$/ {skip=1; next}
  skip && /^      - / {next}
  {skip=0}
  /^  functions:[ \t]*$/ {fn=1}
  /^  [a-z][a-z0-9_-]*:[ \t]*$/ && !/^  functions:/ {fn=0}
  fn && add && /^    environment:[ \t]*$/ {
    print
    print "      GROQ_API_KEY: ${GROQ_API_KEY:-}"
    print "      OPENAI_API_KEY: ${OPENAI_API_KEY:-}"
    print "      VAPID_SUBJECT: ${VAPID_SUBJECT:-}"
    fn=0; next
  }
  {print}
' "$F" > "$F.novy" && mv "$F.novy" "$F"
# starší docker compose na Synology neumí výchozí hodnotu se závorkami ${JWT_JWKS:-{"keys":[]}}
# (storage pak padá na "Unable to parse JWT_JWKS value to JSON"); JWT_JWKS je v .env vyplněné
sed -i -e 's|\${JWT_JWKS:-{"keys":\[\]}}|${JWT_JWKS}|g' -e 's|\${JWT_JWKS:-\${JWT_SECRET}}|${JWT_JWKS}|g' "$F"
E=/volume1/docker/supabase/.env
if [ -f "$E" ]; then
  if grep -q "^COMPOSE_FILE=" "$E"; then sed -i "s|^COMPOSE_FILE=.*|COMPOSE_FILE=$F|" "$E"; else echo "COMPOSE_FILE=$F" >> "$E"; fi
  grep -n "^COMPOSE_FILE=" "$E"
fi
echo "Hotovo. Porty v souboru:"; grep -n "ports:" "$F" || echo "  žádné (správně)"
grep -n "VAPID_SUBJECT" "$F"
