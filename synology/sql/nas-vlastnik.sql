-- Po založení schématu (jako supabase_admin) předá objekty v public roli postgres, stejně jako v cloudu.
do $$
declare r record;
begin
  for r in select c.relname, c.relkind from pg_class c join pg_namespace n on n.oid=c.relnamespace
           where n.nspname='public' and c.relkind in ('r','p','v','m','f') loop
    execute format('alter %s public.%I owner to postgres',
      case r.relkind when 'v' then 'view' when 'm' then 'materialized view' when 'f' then 'foreign table' else 'table' end, r.relname);
  end loop;
  for r in select c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace
           where n.nspname='public' and c.relkind='S'
             and not exists (select 1 from pg_depend d where d.objid=c.oid and d.deptype in ('a','i')) loop
    execute format('alter sequence public.%I owner to postgres', r.relname);
  end loop;
  for r in select p.oid::regprocedure as sig, p.prokind from pg_proc p join pg_namespace n on n.oid=p.pronamespace
           where n.nspname='public' and not exists (select 1 from pg_depend d where d.objid=p.oid and d.deptype='e') loop
    execute format('alter %s %s owner to postgres',
      case r.prokind when 'p' then 'procedure' when 'a' then 'aggregate' else 'function' end, r.sig);
  end loop;
  for r in select t.typname from pg_type t join pg_namespace n on n.oid=t.typnamespace
           where n.nspname='public' and t.typtype in ('e','d')
             and not exists (select 1 from pg_depend d where d.objid=t.oid and d.deptype='e') loop
    execute format('alter type public.%I owner to postgres', r.typname);
  end loop;
end $$;
