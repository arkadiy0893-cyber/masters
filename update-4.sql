-- колонка «опубликовано» (нужна подсказкам, чтобы не учитывать черновики; подробнее — update-5.sql)
alter table public.listings add column if not exists published boolean not null default true;

-- Сайт учится связям между разделами: считает, какие разделы мастера берут вместе.
-- Отдаёт только общие числа (без имён и id), выдуманных демо-мастеров не учитывает.
create or replace function public.tag_pairs()
returns table(a text, b text, n int, na int)
language sql stable security definer set search_path = public as $$
  with baskets as (
    select owner, array_agg(distinct t) as tags from (
      select p.id as owner, jsonb_array_elements_text(case when jsonb_typeof(p.design->'tags') = 'array' then p.design->'tags' else '[]'::jsonb end) as t
        from public.profiles p
      union
      select l.owner_id, unnest(l.tags) from public.listings l where l.published
    ) x
    where t <> '' and not exists (select 1 from auth.users u where u.id = x.owner and u.email like '%@demo.masters')
    group by owner),
  singles as (select t, count(*)::int as c from baskets, unnest(baskets.tags) as t group by t),
  pairs as (
    select x.t as a, y.t as b, count(*)::int as n
      from baskets, unnest(baskets.tags) as x(t), unnest(baskets.tags) as y(t)
     where x.t <> y.t group by 1, 2),
  ranked as (select p.*, s.c, row_number() over (partition by p.a order by p.n desc) as rn
      from pairs p join singles s on s.t = p.a where p.n >= 2)
  select a, b, n, c from ranked where rn <= 30;
$$;
revoke all on function public.tag_pairs() from public;
grant execute on function public.tag_pairs() to anon, authenticated;

-- Свои варианты мастеров становятся общими разделами, когда их написали хотя бы 3 разных мастера
-- в одной и той же сфере (выдуманные демо-мастера не считаются).
create or replace function public.learned_tags()
returns table(t text, cat text, sub text, c int)
language sql stable security definer set search_path = public as $$
  select x.t, l.category, coalesce(l.sub, ''), count(distinct l.owner_id)::int
    from public.listings l, unnest(l.tags) as x(t)
   where l.published and l.category is not null and length(x.t) between 2 and 40
     and not exists (select 1 from auth.users u where u.id = l.owner_id and u.email like '%@demo.masters')
   group by 1, 2, 3
  having count(distinct l.owner_id) >= 3;
$$;
revoke all on function public.learned_tags() from public;
grant execute on function public.learned_tags() to anon, authenticated;
