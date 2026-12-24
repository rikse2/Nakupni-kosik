-- 💳 Věrnostní karty. Spouští se jednou na NASu ve Studiu (SQL Editor). Lze pustit opakovaně, nic nemaže.
-- Kartu vidí ten, kdo ji přidal, a když je sdílená, i jeho rodina. Měnit a mazat ji může jen ten, kdo ji přidal.
create table if not exists public.shop_cards (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  code text not null check (char_length(code) between 1 and 1000),
  fmt text not null check (fmt in ('EAN13','EAN8','UPCA','UPCE','Code128','Code39','Code93','ITF','Codabar','QRCode','PDF417','Aztec','DataMatrix')),
  shared boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists shop_cards_user on public.shop_cards(user_id);
alter table public.shop_cards enable row level security;
revoke all on public.shop_cards from anon;
grant select, insert, update, delete on public.shop_cards to authenticated;

drop policy if exists "karty cist" on public.shop_cards;
create policy "karty cist" on public.shop_cards for select to authenticated
  using (user_id = (select auth.uid()) or (shared and public.in_family(user_id)));
drop policy if exists "karty pridat" on public.shop_cards;
create policy "karty pridat" on public.shop_cards for insert to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "karty menit" on public.shop_cards;
create policy "karty menit" on public.shop_cards for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "karty smazat" on public.shop_cards;
create policy "karty smazat" on public.shop_cards for delete to authenticated
  using (user_id = (select auth.uid()));

notify pgrst, 'reload schema';
