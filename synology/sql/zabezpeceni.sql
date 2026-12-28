-- 🔒 Zabezpečení databáze po převodu na NAS (27. 12. 2026). Spouští se na NASu jako supabase_admin, lze pustit opakovaně.
-- Žádná data nemaže ani nemění. Celé proběhne najednou, při chybě se nezmění nic.
--
-- Proč: Supabase na NASu dává novým tabulkám a funkcím automaticky plná práva i pro nepřihlášené (role anon).
-- Při převodu z cloudu se tak vrátila práva, která tam byla odebraná. Tabulky dál chránila pravidla řádků (RLS),
-- ale funkci push_cfg (soukromý klíč pro oznámení) mohl zavolat kdokoli.
begin;

-- 1) nepřihlášení: k tabulkám ani funkcím nic (aplikace před přihlášením databázi nepotřebuje)
revoke all on all tables in schema public from anon, public;
revoke all on all sequences in schema public from anon, public;
do $$
declare r record;
begin
  for r in select p.oid::regprocedure sig, p.proname, p.prorettype='trigger'::regtype trg
           from pg_proc p join pg_namespace n on n.oid=p.pronamespace
           where n.nspname='public' and p.prokind in ('f','p')
             and not exists (select 1 from pg_depend d where d.objid=p.oid and d.deptype='e') loop
    execute format('revoke all on routine %s from public, anon', r.sig);
    if r.trg or r.proname in ('push_cfg','push_job') then
      -- spouštěče a push funkce nikdo z aplikace nevolá (push jen serverová funkce)
      execute format('revoke all on routine %s from authenticated', r.sig);
    else
      execute format('grant execute on routine %s to authenticated', r.sig);
    end if;
    execute format('grant execute on routine %s to service_role', r.sig);
  end loop;
end $$;

-- 2) přihlášení: jen to, co aplikace opravdu dělá (o řádcích dál rozhodují pravidla RLS)
revoke truncate, references, trigger on all tables in schema public from authenticated;
revoke all on public.profiles from authenticated;       -- role a rodinu mění jen správce přes admin-users
grant select on public.profiles to authenticated;
revoke all on public.login_events from authenticated;   -- log přihlášení se z aplikace jen čte
grant select on public.login_events to authenticated;
revoke update on public.shop_trips from authenticated;  -- u dokončeného nákupu jde změnit jen zaplacená částka
grant update (total) on public.shop_trips to authenticated;

-- 3) ochrana řádků musí být zapnutá na každé tabulce
do $$
declare r record;
begin
  for r in select c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace
           where n.nspname='public' and c.relkind in ('r','p') and not c.relrowsecurity loop
    execute format('alter table public.%I enable row level security', r.relname);
    raise notice 'RLS byla vypnutá, zapínám: %', r.relname;
  end loop;
end $$;

-- 4) oznámení smí server posílat jen skutečným službám (Apple, Google, Mozilla, Microsoft), ne na adresy v domácí síti
alter table public.push_subs drop constraint if exists push_subs_endpoint_ok;
alter table public.push_subs add constraint push_subs_endpoint_ok check (
  endpoint ~ '^https://([a-z0-9-]+\.)*(googleapis\.com|push\.apple\.com|push\.services\.mozilla\.com|notify\.windows\.com)/') not valid;

-- 5) ať se to neopakuje: nové tabulky a funkce už pro nepřihlášené nic nedostanou
do $$
declare o text;
begin
  foreach o in array array['postgres','supabase_admin'] loop
    execute format('alter default privileges for role %I in schema public revoke all on tables from anon', o);
    execute format('alter default privileges for role %I in schema public revoke all on sequences from anon', o);
    execute format('alter default privileges for role %I in schema public revoke all on functions from anon', o);
    execute format('alter default privileges for role %I revoke execute on functions from public', o);
  end loop;
end $$;

-- 6) pořadí oddělení v obchodě smí měnit celá rodina (dřív se úprava obchodu od jiného člena neuložila)
do $$ begin
  if exists (select 1 from pg_policies where schemaname='public' and tablename='shop_stores' and policyname='stores own update') then
    alter policy "stores own insert" on public.shop_stores with check (public.in_family(user_id));
    alter policy "stores own update" on public.shop_stores with check (public.in_family(user_id));
  end if;
end $$;

-- 7) volba „Sdílet se všemi uživateli“ zrušená: k cizím datům jen vlastní rodina, správce jen u účtů, které s ním sdílejí
create or replace function public.can_access(owner uuid) returns boolean language sql stable security definer set search_path to 'public' as $f$
 select owner = auth.uid() or public.in_family(owner) or exists(select 1 from public.profiles o where o.id=owner and o.share_admin and public.is_admin()) $f$;

commit;
notify pgrst, 'reload schema';

-- ---------- kontrola (jen vypíše, pošli výsledek Claudovi; nejsou v něm žádná data ani hesla) ----------
\echo '=== nepřihlášení: tabulky (má být 0) a funkce (má být 0)'
select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace
 where n.nspname='public' and c.relkind in ('r','p','v','m') and has_table_privilege('anon',c.oid,'select,insert,update,delete');
select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and has_function_privilege('anon',p.oid,'execute')
   and not exists (select 1 from pg_depend d where d.objid=p.oid and d.deptype='e');
\echo '=== pravidla řádků'
select tablename, policyname, cmd, roles, qual, with_check from pg_policies where schemaname='public' order by 1,3,2;
\echo '=== funkce'
select p.oid::regprocedure funkce, p.prosecdef "security definer", p.proconfig nastaveni,
       has_function_privilege('authenticated',p.oid,'execute') prihlaseni
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and not exists (select 1 from pg_depend d where d.objid=p.oid and d.deptype='e') order by 1;
\echo 'Hotovo.'
