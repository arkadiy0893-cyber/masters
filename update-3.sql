-- Объявления: у одного человека может быть несколько (фотограф, штукатур…), у каждого своё фото, название и разделы.
create table if not exists public.listings (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  photo_url text,
  category text,
  sub text,
  tags text[] not null default '{}',
  rating numeric,
  created_at timestamptz not null default now()
);
create index if not exists listings_owner_idx on public.listings(owner_id);
alter table public.listings enable row level security;
drop policy if exists "listings are public" on public.listings;
-- если уже стоят черновики (update-5), публичное правило не возвращаем — иначе черновики снова станут видны всем
do $$ begin if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'listings' and policyname = 'published listings or own drafts') then
  create policy "listings are public" on public.listings for select to anon, authenticated using (true); end if; end $$;
drop policy if exists "own listings insert" on public.listings;
create policy "own listings insert" on public.listings for insert to authenticated with check (owner_id = auth.uid());
drop policy if exists "own listings update" on public.listings;
create policy "own listings update" on public.listings for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists "own listings delete" on public.listings;
create policy "own listings delete" on public.listings for delete to authenticated using (owner_id = auth.uid());

-- фото вымышленных мастеров (если ещё не ставили)
update public.profiles set avatar_url = 'https://arkadiy0893-cyber.github.io/masters/photos/aurora-brows.jpg' where id = '35c34275-65de-5a51-b966-72c1f6b7516f';
update public.profiles set avatar_url = 'https://arkadiy0893-cyber.github.io/masters/photos/marina-face.jpg' where id = '4d29acfd-e8e7-5f7d-8049-975ef2ac31ef';
update public.profiles set avatar_url = 'https://arkadiy0893-cyber.github.io/masters/photos/massage-back.jpg' where id = '8c8c3de1-7a07-5504-8758-dabd4c83b26c';
update public.profiles set avatar_url = 'https://arkadiy0893-cyber.github.io/masters/photos/massage-face.jpg' where id = '761195b9-9f76-5d2c-9859-6a0cfa85b2c8';
update public.profiles set avatar_url = 'https://arkadiy0893-cyber.github.io/masters/photos/handyman-drill.jpg' where id = '84cf7ef7-f954-599c-a380-051156f3ff64';
update public.profiles set avatar_url = 'https://images.pexels.com/photos/5691521/pexels-photo-5691521.jpeg?auto=compress&cs=tinysrgb&fit=crop&w=900&h=1125' where id = 'b033372f-68c7-5424-b6dd-087620148da0';
update public.profiles set avatar_url = 'https://images.pexels.com/photos/4735904/pexels-photo-4735904.jpeg?auto=compress&cs=tinysrgb&fit=crop&w=900&h=1125' where id = '11cb6146-0763-57bb-a539-3cf21eeb1ffb';
update public.profiles set avatar_url = 'https://images.pexels.com/photos/3807517/pexels-photo-3807517.jpeg?auto=compress&cs=tinysrgb&fit=crop&w=900&h=1125' where id = 'b6293394-5bc9-5b84-b0b4-44ee34cfaa01';
update public.profiles set avatar_url = 'https://images.pexels.com/photos/6503100/pexels-photo-6503100.jpeg?auto=compress&cs=tinysrgb&fit=crop&w=900&h=1125' where id = '6645807e-c04b-5f98-9fee-fd0254344011';

-- каждому, у кого уже есть страница, — первое объявление из того, что на ней написано
insert into public.listings (owner_id, title, photo_url, category, sub, tags, rating, created_at)
select p.id, coalesce(nullif(p.specialty, ''), 'Мастер'), p.avatar_url, p.category, p.design->>'sub',
       coalesce(array(select jsonb_array_elements_text(case when jsonb_typeof(p.design->'tags') = 'array' then p.design->'tags' else '[]'::jsonb end)), '{}'),
       p.rating, p.created_at
from public.profiles p
where p.is_master and not exists (select 1 from public.listings l where l.owner_id = p.id);

-- бесплатный профиль: не больше 50 фото работ (проверка и на сервере)
create or replace function public.works_limit() returns trigger language plpgsql as $$
begin
  if (select count(*) from public.works where master_id = new.master_id) >= 50 then
    raise exception 'В бесплатном профиле можно до 50 фото работ';
  end if;
  return new;
end $$;
drop trigger if exists works_limit on public.works;
create trigger works_limit before insert on public.works for each row execute function public.works_limit();

-- мессенджер: голосовые и фото в переписке
alter table public.messages add column if not exists audio_url text;
alter table public.messages add column if not exists image_url text;

-- кабинет администратора: личный лимит фото работ и роль администратора
alter table public.profiles add column if not exists photo_limit int not null default 50;
alter table public.profiles add column if not exists is_admin boolean not null default false;
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select is_admin from public.profiles where id = auth.uid()), false)
$$;
-- менять лимит и роль может только администратор (или вы сами здесь, в SQL Editor)
create or replace function public.guard_admin_fields() returns trigger language plpgsql as $$
begin
  if (new.photo_limit is distinct from old.photo_limit or new.is_admin is distinct from old.is_admin)
     and auth.uid() is not null and not public.is_admin() then
    raise exception 'Только администратор может менять лимит фото и роли';
  end if;
  return new;
end $$;
drop trigger if exists guard_admin_fields on public.profiles;
create trigger guard_admin_fields before update on public.profiles for each row execute function public.guard_admin_fields();
drop policy if exists "admin updates profiles" on public.profiles;
create policy "admin updates profiles" on public.profiles for update to authenticated using (public.is_admin()) with check (public.is_admin());
create or replace function public.works_limit() returns trigger language plpgsql as $$
declare lim int;
begin
  select coalesce(photo_limit, 50) into lim from public.profiles where id = new.master_id;
  if (select count(*) from public.works where master_id = new.master_id) >= coalesce(lim, 50) then
    raise exception 'Достигнут лимит фото работ (%)', coalesce(lim, 50);
  end if;
  return new;
end $$;
-- вы — администратор (ваш аккаунт: Arkadiy Chernyshev)
update public.profiles set is_admin = true where id::text like 'af643cb%';

-- реклама объявлений: зона показа и срок; порядок (круги, сдвиг каждый час, «выстрелы» по рейтингу) считает сайт
create table if not exists public.ads (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  zone text not null default 'city' check (zone in ('district','city','region','country','radius')),
  city text,
  lat double precision, lng double precision, radius_km int,
  paid_at timestamptz not null default now(),
  until timestamptz not null default now() + interval '30 days'
);
create index if not exists ads_until_idx on public.ads(until);
alter table public.ads enable row level security;
drop policy if exists "ads are public" on public.ads;
create policy "ads are public" on public.ads for select to anon, authenticated using (true);
-- пока оплаты нет — мастер включает рекламу сам (тестовый режим); когда подключим оплату, это правило заменим
do $$ begin if not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'listings' and column_name = 'published') then
  drop policy if exists "own ads insert" on public.ads;
  create policy "own ads insert" on public.ads for insert to authenticated with check (owner_id = auth.uid() and exists (select 1 from public.listings l where l.id = listing_id and l.owner_id = auth.uid())); end if; end $$;
drop policy if exists "admin ads" on public.ads;
create policy "admin ads" on public.ads for all to authenticated using (public.is_admin()) with check (public.is_admin());
-- кто уже был «в рекламе» — переносим
insert into public.ads (listing_id, owner_id, zone, city, paid_at, until)
select l.id, p.id, 'city', p.city, now() - interval '1 day', p.promoted_until
from public.profiles p join public.listings l on l.owner_id = p.id
where p.promoted_until > now() and not exists (select 1 from public.ads a where a.listing_id = l.id);

-- объявление как на Авито: описание, цена, ещё фото
alter table public.listings add column if not exists description text;
alter table public.listings add column if not exists price int;
alter table public.listings add column if not exists price_from boolean not null default false;
alter table public.listings add column if not exists photos text[] not null default '{}';

-- контакты мастера видны только вошедшим: отдельная таблица
create table if not exists public.contacts (owner_id uuid primary key references public.profiles(id) on delete cascade, phone text, address text, hours text);
alter table public.contacts enable row level security;
drop policy if exists "contacts for signed in" on public.contacts;
create policy "contacts for signed in" on public.contacts for select to authenticated using (true);
drop policy if exists "own contacts insert" on public.contacts;
create policy "own contacts insert" on public.contacts for insert to authenticated with check (owner_id = auth.uid());
drop policy if exists "own contacts update" on public.contacts;
create policy "own contacts update" on public.contacts for update to authenticated using (owner_id = auth.uid());
-- «Проверенный профиль» — ставит только администратор
alter table public.profiles add column if not exists verified boolean not null default false;
create or replace function public.guard_admin_fields() returns trigger language plpgsql as $$
begin
  if (new.photo_limit is distinct from old.photo_limit or new.is_admin is distinct from old.is_admin or new.verified is distinct from old.verified)
     and auth.uid() is not null and not public.is_admin() then
    raise exception 'Только администратор может менять лимит, проверку и роли';
  end if;
  return new;
end $$;
-- телефон из личных данных гостям (без входа) не отдаётся
do $$ declare cols text; begin
  select string_agg(quote_ident(column_name), ',') into cols from information_schema.columns where table_schema = 'public' and table_name = 'profiles' and column_name <> 'phone';
  execute 'revoke select on public.profiles from anon';
  execute format('grant select (%s) on public.profiles to anon', cols);
end $$;

-- объявление: блок «О работе» (опыт, состав, когда на связи, договор, гарантия, мин. заказ, материалы, выезд, тип цены)
alter table public.listings add column if not exists details jsonb not null default '{}'::jsonb;
