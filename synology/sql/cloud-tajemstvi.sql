-- Spusť v Supabase CLOUDU (SQL Editor). Jen čte, nic nemění.
-- Zobrazí tři tajné hodnoty pro připomínky; zkopíruj je do sql/nas-tajemstvi.sql na NASu.
-- Nikam je neposílej a nedávej do GitHubu.
select name, decrypted_secret from vault.decrypted_secrets
where name in ('push_vapid_public','push_vapid_private','push_cron_key')
order by name;
