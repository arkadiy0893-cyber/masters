-- Проверка базы: даёт странице «Проверка базы» список того, что уже установлено
-- (таблицы, колонки, функции, правила доступа, триггеры, хранилище). Только названия, без данных.
-- Можно запускать сколько угодно раз.
create or replace function public.db_checks()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'columns',   (select coalesce(jsonb_agg(table_name || '.' || column_name), '[]'::jsonb) from information_schema.columns where table_schema = 'public'),
    'functions', (select coalesce(jsonb_agg(proname), '[]'::jsonb) from pg_proc where pronamespace = 'public'::regnamespace),
    'policies',  (select coalesce(jsonb_agg(tablename || ':' || policyname), '[]'::jsonb) from pg_policies where schemaname in ('public', 'storage')),
    'triggers',  (select coalesce(jsonb_agg(tgname), '[]'::jsonb) from pg_trigger where not tgisinternal),
    'buckets',   (select coalesce(jsonb_agg(id), '[]'::jsonb) from storage.buckets));
$$;
revoke all on function public.db_checks() from public;
grant execute on function public.db_checks() to authenticated;
