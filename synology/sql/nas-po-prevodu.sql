-- Spouští se na NASu po nahrání dat (skript prevod-dat.sh). Lze pustit opakovaně.

-- 1) nový účet -> automaticky profil (trigger na auth.users se s public schématem nepřenese)
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- 2) živá synchronizace mezi telefony (realtime)
do $$
begin
  if not exists (select 1 from pg_publication where pubname='supabase_realtime') then
    create publication supabase_realtime;
  end if;
end $$;
do $$
declare t text;
begin
  foreach t in array array['shop_items','shop_lists','shop_home'] loop
    if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- 3) hodinová připomínka nedokončeného nákupu (volá edge funkci přímo uvnitř Dockeru)
create extension if not exists pg_cron;
create extension if not exists pg_net;
select cron.unschedule(jobid) from cron.job where jobname='push-remind';
select cron.schedule('push-remind', '5 * * * *', $job$
  select net.http_post(url:='http://kong:8000/functions/v1/push-remind',
    headers:='{"Content-Type":"application/json"}'::jsonb,
    body:=jsonb_build_object('key',(select decrypted_secret from vault.decrypted_secrets where name='push_cron_key')))
$job$);

-- 3b) funkce připomínek čtou tajné klíče z vaultu; na Synology k němu role postgres nemá přístup,
--     proto je vlastní supabase_admin (SECURITY DEFINER, volat je smí dál jen service_role)
alter function public.push_cfg() owner to supabase_admin;
alter function public.push_job(text, boolean) owner to supabase_admin;

-- 4) kontrola: počty řádků
select 'profiles' t, count(*) from public.profiles
union all select 'shop_lists', count(*) from public.shop_lists
union all select 'shop_items', count(*) from public.shop_items
union all select 'shop_history', count(*) from public.shop_history
union all select 'auth.users', count(*) from auth.users;
