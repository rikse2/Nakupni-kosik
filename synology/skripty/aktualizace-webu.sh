#!/bin/sh
# Stáhne aktuální verzi aplikace z GitHubu do /volume1/docker/kosik/aplikace (Plánovač úloh, každých 10 minut, uživatel root).
# config.js na NASu (adresa databáze) se nepřepisuje. Složka synology/ se na web nekopíruje.
set -e
WEB=/volume1/docker/kosik/aplikace
mkdir -p "$WEB"
TMP=/tmp/kosik-update; rm -rf "$TMP"; mkdir -p "$TMP"
curl -fsSL https://codeload.github.com/rikse2/nakupni-kosik/tar.gz/refs/heads/main | tar -xz -C "$TMP" --strip-components=1
[ -f "$TMP/index.html" ] || { echo "Stažení selhalo"; exit 1; }
for f in index.html data.js sw.js manifest.json apple-touch-icon.png icon-192.png icon-512.png icon-maskable.png; do
  [ -f "$TMP/$f" ] && cp -f "$TMP/$f" "$WEB/$f"
done
mkdir -p "$WEB/vendor" && cp -rf "$TMP/vendor/." "$WEB/vendor/"
[ -f "$WEB/config.js" ] || cp "$(dirname "$0")/../config.nas.js" "$WEB/config.js"
rm -rf "$TMP"
