# Nákupní košík na Synology

Balíček pro přenos aplikace i databáze ze Supabase cloudu na Synology DS225+.
Celý postup s vysvětlením je v dokumentu „Přenos Nákupního košíku na Synology DS225+“.

| Soubor | K čemu |
| --- | --- |
| `env-doplnky.txt` | co nastavit v `.env` Supabase a v `docker-compose.yml` |
| `functions/*` | edge funkce admin-users, push-remind, log-login, stt → do `volumes/functions/` |
| `sql/cloud-tajemstvi.sql` | spustit v cloudu, ukáže klíče pro připomínky (jen čte) |
| `sql/nas-tajemstvi.sql` | doplnit ty klíče, skript je vloží na NAS (necommitovat s hodnotami!) |
| `sql/nas-po-prevodu.sql` | trigger nových účtů, realtime, hodinový cron |
| `skripty/prevod-dat.sh` | převod dat z cloudu na NAS (cloud jen čte) |
| `skripty/zaloha-db.sh` | noční záloha databáze |
| `skripty/aktualizace-webu.sh` | NAS si stahuje novou verzi aplikace z GitHubu |
| `config.nas.js` | adresa databáze pro web na NASu → `/volume1/web/kosik/config.js` |

Adresy: web `https://kosik.rikse.cz`, databáze/API `https://kosik-api.rikse.cz` (obě přes Cloudflare).

Složky na NASu:
- `/volume1/docker/supabase` – Supabase (složka `docker` z repozitáře supabase/supabase)
- `/volume1/docker/kosik` – tento balíček (skripty, sql, zálohy)
- `/volume1/web/kosik` – samotná aplikace
