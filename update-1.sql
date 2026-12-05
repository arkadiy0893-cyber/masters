-- Обновление 1: оформление страницы мастера и фотографии
-- Supabase → SQL Editor → New query → вставить → Run

alter table public.profiles
  add column if not exists specialty  text,
  add column if not exists bio        text,
  add column if not exists avatar_url text,
  add column if not exists cover_url  text,
  add column if not exists theme      text not null default 'warm',
  add column if not exists show_prices boolean not null default false,
  add column if not exists design jsonb,
  add column if not exists slides jsonb,
  add column if not exists category text;

-- Хранилище для фото (обложки, логотипы)
insert into storage.buckets (id, name, public)
values ('media', 'media', true)
on conflict (id) do nothing;

-- Смотреть фото могут все, загружать и менять только в свою папку
create policy "media read" on storage.objects
  for select using (bucket_id = 'media');
create policy "media upload own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'media' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "media update own" on storage.objects
  for update to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "media delete own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = auth.uid()::text);

-- Реклама и рейтинг (рейтинг пока задаём вручную, позже его будет считать сайт)
alter table public.profiles
  add column if not exists promoted_until timestamptz,
  add column if not exists rating numeric(3,1);

-- Мастер не может сам включить себе рекламу или поменять рейтинг
revoke update on public.profiles from authenticated, anon;
grant update (display_name, phone, city, is_master, specialty, bio, avatar_url, cover_url, theme, show_prices, design, slides, category)
  on public.profiles to authenticated;

-- Фотографии работ мастера (сетка на его странице)
create table if not exists public.works (
  id bigint generated always as identity primary key,
  master_id uuid not null references public.profiles(id) on delete cascade,
  image_url text not null,
  caption text,
  created_at timestamptz not null default now()
);
alter table public.works enable row level security;
create policy "works read"  on public.works for select to authenticated using (true);
create policy "works write" on public.works for all to authenticated
  using (master_id = auth.uid()) with check (master_id = auth.uid());

-- Сторис мастера (видны 24 часа)
create table if not exists public.stories (
  id bigint generated always as identity primary key,
  master_id uuid not null references public.profiles(id) on delete cascade,
  image_url text not null,
  caption text,
  created_at timestamptz not null default now()
);
alter table public.stories enable row level security;
create policy "stories read"  on public.stories for select to authenticated using (true);
create policy "stories write" on public.stories for all to authenticated
  using (master_id = auth.uid()) with check (master_id = auth.uid());

-- Вход через ВКонтакте, Яндекс, Google: имя берём из данных сервиса
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'display_name', new.raw_user_meta_data->>'full_name',
                           new.raw_user_meta_data->>'name', new.email, 'Новый пользователь'));
  return new;
end; $$;
