-- Пакет обновлений №7 (6 декабря 2026): оценки друг друга, рейтинг с поправкой на характер, рейтинг раз в месяц, рейтинг клиента.
-- Supabase → SQL Editor → New query → вставить целиком → Run. Можно запускать повторно.

-- Оценки друг друга после визита (6 декабря).
-- Оценка: по каждому пункту «плюс» (+1) или «минус» (-1). Всё, что не отмечено минусом, — плюс; если оценку после визита не поставили вовсе — тоже плюсы,
-- но автоматические плюсы (и пунктуальность по отметкам) весят вдвое меньше: кто потратил время и оценил сам — его плюс весомее.
-- Пунктуальность клиента не ставится руками — берётся из отметок мастера (пришёл / опоздал / не пришёл / поздняя отмена).
create table if not exists public.reviews (
  id bigserial primary key,
  order_id bigint not null references public.orders(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  target_id uuid not null references public.profiles(id) on delete cascade,
  target_role text not null check (target_role in ('master', 'client')),
  scores jsonb not null default '{}'::jsonb,   -- {"quality": 1, "behavior": -1, …}: +1 или -1
  body text check (body is null or length(body) <= 1000),
  created_at timestamptz not null default now(),
  unique (order_id, author_id));
alter table public.reviews enable row level security;

-- Оценить можно только после настоящего визита (мастер отметил «пришёл»), только другую сторону этой записи, один раз.
drop policy if exists "review after visit" on public.reviews;
create policy "review after visit" on public.reviews for insert to authenticated
  with check (author_id = auth.uid() and exists (
    select 1 from public.orders o where o.id = order_id and o.status = 'done' and coalesce(o.outcome, 'came') in ('came', 'late')
      and ((o.client_id = auth.uid() and o.master_id = target_id and target_role = 'master')
        or (o.master_id = auth.uid() and o.client_id = target_id and target_role = 'client'))
      and o.client_id <> o.master_id));
-- Отзывы о мастерах видят все; отзывы о клиентах — только вошедшие (мастера).
drop policy if exists "reviews readable" on public.reviews;
create policy "reviews readable" on public.reviews for select to anon, authenticated
  using (target_role = 'master' or auth.uid() is not null);

-- Рейтинг с поправкой на характер оценивающего.
-- У каждого автора: средняя (mu) его оценок против средней по сайту. Придира (mu низкая) — его оценки сдвигаются вверх, т.е. минусы мягче, плюсы весомее;
-- добряк (mu высокая) — наоборот. Пока у автора меньше 5 оценок — без поправки.
-- Кого другие часто ставят «минус» за поведение (вспыльчивый) — его оценки весят меньше.
-- Итог по человеку тянется к нейтральному, пока оценок мало (2 «нейтральных» голоса в запасе).
-- Все оценки о человеке по пунктам, уже с поправками: oid — визит (запись), side — о нём как о мастере или как о клиенте.
create or replace function public.person_scores(p uuid)
returns table(oid bigint, at timestamptz, side text, crit text, id bigint, v numeric, w numeric)
language sql stable security definer set search_path = public as $$
  with man as (   -- поставленные оценки по пунктам
    select r.order_id as oid, r.target_role as side, r.id, r.author_id, r.target_id, k as crit, (v::text)::numeric as v
      from public.reviews r, jsonb_each(r.scores) as e(k, v)
     where jsonb_typeof(v) = 'number'),
  auto as (   -- визит был, а оценку не поставили: всё, что не минус, — плюс
    select o.id as oid, 'client'::text as side, -o.id as id, o.master_id as author_id, o.client_id as target_id, c.crit, 1::numeric as v
      from public.orders o, unnest(array['behavior', 'pay']) as c(crit)
     where o.status = 'done' and coalesce(o.outcome, 'came') in ('came', 'late') and o.client_id <> o.master_id
       and not exists (select 1 from public.reviews r where r.order_id = o.id and r.author_id = o.master_id)
    union all
    select o.id, 'master', -o.id - 1000000000, o.client_id, o.master_id, c.crit, 1
      from public.orders o, unnest(array['quality', 'behavior', 'time', 'clean', 'price']) as c(crit)
     where o.status = 'done' and coalesce(o.outcome, 'came') in ('came', 'late') and o.client_id <> o.master_id
       and not exists (select 1 from public.reviews r where r.order_id = o.id and r.author_id = o.client_id)
    union all   -- пунктуальность клиента — из отметок мастера
    select o.id, 'client', -o.id - 2000000000, o.master_id, o.client_id, 'punct',
           case o.outcome when 'came' then 1 when 'late' then -0.5 when 'latecancel' then -0.5 else -1 end
      from public.orders o where o.outcome in ('came', 'late', 'noshow', 'latecancel') and o.client_id <> o.master_id),
  s as (select oid, side, id, author_id, target_id, crit, v from man union all select oid, side, id, author_id, target_id, crit, v from auto),
  g as (select avg(v) as mu from man),   -- характер считаем только по оценкам, поставленным руками
  a as (select author_id, avg(v) as mu, count(distinct id) as n from man group by author_id),
  temper as (   -- как другие оценивают поведение автора (вспыльчивость)
    select target_id as author_id, avg(v) as pol from s where crit = 'behavior' group by target_id)
  select s.oid, coalesce(o.scheduled_at, o.created_at), s.side, s.crit, s.id,
         least(1, greatest(-1, case when s.id > 0 and a.n >= 5 then s.v - 0.5 * (a.mu - g.mu) else s.v end)),   -- снимаем половину привычного перекоса автора
         (case when t.pol is not null and t.pol < 0 then greatest(0.5, 1 + t.pol / 2) else 1 end)
           * (case when s.id < 0 then 0.5 else 1 end)   -- автоматическое (не оценили, пунктуальность по отметкам) — вдвое легче поставленного руками
    from s join public.orders o on o.id = s.oid left join a using (author_id) cross join g left join temper t using (author_id)
   where s.target_id = p;
$$;
revoke all on function public.person_scores(uuid) from public;

-- Сводка для показа: по пунктам и в целом (пока оценок мало — тянется к нейтральному).
create or replace function public.person_rating(p uuid)
returns table(crit text, score numeric, n int, overall numeric, total int)
language sql stable security definer set search_path = public as $$
  with adj as (select * from public.person_scores(p)),
  per as (select crit, sum(v * w) / (sum(w) + 2) as score, count(*)::int as n from adj group by crit),
  vis as (select oid, sum(v * w) / sum(w) as v, avg(w) as w, bool_or(id > 0) as hand from adj group by oid),   -- один визит = один голос
  tot as (select sum(v * w) / (sum(w) + 2) as overall, (select count(*) from vis where hand)::int as total from vis)
  select per.crit, round(per.score, 2), per.n, round(tot.overall, 2), tot.total from per cross join tot;
$$;
revoke all on function public.person_rating(uuid) from public;
grant execute on function public.person_rating(uuid) to anon, authenticated;

-- Сдвиг рейтинга за месяц: каждый визит месяца — равная доля (из 10 визитов каждый = 10%).
-- Визит, где всё «плюс», даёт +долю, где всё «минус» — −долю, смешанный — пропорционально. Итог от −1 до +1.
create or replace function public.person_month(p uuid, side_ text, since timestamptz)
returns numeric language sql stable security definer set search_path = public as $$
  with vis as (select oid, sum(v * w) / sum(w) as v, avg(w) as w from public.person_scores(p) where side = side_ and at >= since group by oid)
  select round(sum(v * w) / nullif(sum(w), 0), 2) from vis;
$$;
revoke all on function public.person_month(uuid, text, timestamptz) from public;

-- Рейтинг меняется раз в месяц и не больше чем на 1 за месяц (шкала смайлика от -5 до +5).
-- Новичок — жёлтый (0). Раз в 30 дней рейтинг сдвигается на итог месяца (person_month): от −1 до +1.
-- Пример: 10 визитов, 7 «всё хорошо» и 3 «всё плохо» → +0,4; визитов не было — рейтинг не меняется.
-- Пересчёт запускает сам сайт при открытии (функция ничего не делает, если месяц ещё не прошёл) — отдельный планировщик не нужен.
drop trigger if exists reviews_rerate on public.reviews;
drop function if exists public.reviews_rerate();
alter table public.profiles add column if not exists client_rating numeric(3,1);   -- рейтинг как клиента
alter table public.profiles add column if not exists rated_at timestamptz;          -- когда рейтинг последний раз менялся
create or replace function public.rerate_due() returns int language plpgsql security definer set search_path = public as $$
declare p record; tm numeric; tc numeric; n int := 0;
begin
  perform set_config('app.rerate', '1', true);
  for p in select id, rating, client_rating, rated_at, is_master from public.profiles
            where rated_at is null or rated_at < now() - interval '30 days' limit 500 loop
    if p.rated_at is null then   -- первый раз: просто запоминаем начало отсчёта
      update public.profiles set rated_at = now() where id = p.id;
    else
      tm := public.person_month(p.id, 'master', p.rated_at);   -- от −1 до +1: на столько сдвинется рейтинг
      tc := public.person_month(p.id, 'client', p.rated_at);
      update public.profiles set
        rating = case when p.is_master and tm is not null then least(5, greatest(-5, round(coalesce(p.rating, 0) + tm, 1))) else rating end,
        client_rating = case when tc is not null then least(5, greatest(-5, round(coalesce(p.client_rating, 0) + tc, 1))) else client_rating end,
        rated_at = now()
      where id = p.id;
    end if;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function public.rerate_due() from public;
grant execute on function public.rerate_due() to anon, authenticated;

-- Рейтинг в профиле меняет только пересчёт по оценкам или администратор (сам себе мастер его не поднимет).
create or replace function public.guard_rating() returns trigger language plpgsql as $$
begin
  if (new.rating is distinct from old.rating or new.client_rating is distinct from old.client_rating or new.rated_at is distinct from old.rated_at)
     and auth.uid() is not null
     and coalesce(current_setting('app.rerate', true), '') <> '1' and not public.is_admin() then
    new.rating := old.rating; new.client_rating := old.client_rating; new.rated_at := old.rated_at;
  end if;
  return new;
end $$;
drop trigger if exists guard_rating on public.profiles;
create trigger guard_rating before update on public.profiles for each row execute function public.guard_rating();
