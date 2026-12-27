#!/bin/sh
# Stáhne aktuální verzi aplikace z GitHubu do /volume1/docker/kosik/aplikace (Plánovač úloh, každých 10 minut, uživatel root).
# config.js na NASu (adresa databáze) se nepřepisuje. Složka synology/ se na web nekopíruje.
set -e
WEB=/volume1/docker/kosik/aplikace
mkdir -p "$WEB"
TMP=$(mktemp -d /tmp/kosik-update.XXXXXX); trap 'rm -rf "$TMP"' EXIT
curl -fsSL https://codeload.github.com/rikse2/nakupni-kosik/tar.gz/refs/heads/main | tar -xz -C "$TMP" --strip-components=1
[ -f "$TMP/index.html" ] || { echo "Stažení selhalo"; exit 1; }
# index.html až nakonec, aby se nová stránka nikdy nepotkala se starými soubory
mkdir -p "$WEB/vendor" && cp -rf "$TMP/vendor/." "$WEB/vendor/"
for f in data.js manifest.json apple-touch-icon.png icon-192.png icon-512.png icon-maskable.png sw.js index.html; do
  if [ -f "$TMP/$f" ]; then cp "$TMP/$f" "$WEB/.$f.novy" && mv -f "$WEB/.$f.novy" "$WEB/$f"; fi
done
[ -f "$WEB/config.js" ] || cp "$(dirname "$0")/../config.nas.js" "$WEB/config.js"
