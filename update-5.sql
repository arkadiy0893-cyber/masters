-- Черновики объявлений: в ленту попадает только опубликованное. Старые объявления остаются опубликованными.
alter table public.listings add column if not exists published boolean not null default true;
