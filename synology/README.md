# Nákupní košík na Synology

Balíček pro přenos aplikace i databáze ze Supabase cloudu na Synology DS225+.
Celý postup je v dokumentu „Přenos Nákupního košíku na Synology DS225+“.

Jedna adresa, jeden port: Cloudflare `kosik.rikse.cz` → `http://192.168.1.10:8091` → kontejner `kosik-web` (nginx).
Ten servíruje aplikaci a cesty `/rest/v1/`, `/auth/v1/`, `/realtime/v1/`, `/functions/v1/`, `/storage/v1/` předává do Supabase.
Supabase sám žádný port na NASu nezabírá. Administrace (Studio) jde otevřít jen doma na `http://192.168.1.10:8091`.

| Soubor | K čemu |
| --- | --- |
| `web/docker-compose.yml`, `web/nginx.conf` | projekt `kosik-web` v Container Manageru (port 8091) |
| `skripty/upravit-supabase.sh` | odebere Supabase porty, přidá proměnné funkcím |
| `env-doplnky.txt` | co nastavit v `.env` Supabase |
| `functions/*` | edge funkce → `/volume1/docker/supabase/volumes/functions/` |
| `sql/cloud-tajemstvi.sql` | spustit v cloudu, ukáže klíče pro připomínky (jen čte) |
| `sql/nas-tajemstvi.sql` | doplnit ty klíče (s hodnotami nikdy do GitHubu!) |
| `sql/nas-vlastnik.sql` | předá tabulky a funkce roli postgres jako v cloudu |
| `sql/zabezpeceni.sql` | práva v databázi jen pro přihlášené, po každém převodu dat pustit znovu |
| `skripty/zabezpeceni-nas.sh` | jedním příkazem: záloha, `zabezpeceni.sql`, nový `nginx.conf`, skripty (při chybě vrátí web zpět) |
| `sql/nas-po-prevodu.sql` | trigger nových účtů, realtime, hodinový cron |
| `skripty/prevod-dat.sh` | převod dat z cloudu na NAS (cloud jen čte) |
| `skripty/zaloha-db.sh` | noční záloha databáze |
| `skripty/aktualizace-webu.sh` | NAS si stahuje novou verzi aplikace z GitHubu |
| `config.nas.js` | adresa databáze pro web na NASu → `/volume1/docker/kosik/aplikace/config.js` |

Složky na NASu:
- `/volume1/docker/supabase` – Supabase (složka `docker` z repozitáře supabase/supabase)
- `/volume1/docker/kosik` – tento balíček (skripty, sql, web, zálohy)
- `/volume1/docker/kosik/aplikace` – samotná aplikace (založí ji skript aktualizace-webu.sh)
