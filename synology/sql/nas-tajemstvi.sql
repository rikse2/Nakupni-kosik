-- Spouští se na NASu (skript prevod-dat.sh to udělá sám), NE v cloudu.
-- Doplň hodnoty z cloud-tajemstvi.sql místo VLOZ_... a soubor pak NEcommituj do GitHubu.
delete from vault.secrets where name in ('push_vapid_public','push_vapid_private','push_cron_key');
select vault.create_secret('VLOZ_push_vapid_public',  'push_vapid_public');
select vault.create_secret('VLOZ_push_vapid_private', 'push_vapid_private');
select vault.create_secret('VLOZ_push_cron_key',      'push_cron_key');
