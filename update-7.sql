-- Пакет обновлений №7 — копится. Пока НЕ выполнять (пакеты до update-6 включительно выполнены).
-- Сюда дописываются новые SQL-строки, пока Аркадий не скажет «закидываем пакет».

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
create or replace function public.person_rating(p uuid)
returns table(crit text, score numeric, n int, overall numeric, total int)
language sql stable security definer set search_path = public as $$
  with man as (   -- поставленные оценки по пунктам
    select r.id, r.author_id, r.target_id, k as crit, (v::text)::numeric as v
      from public.reviews r, jsonb_each(r.scores) as e(k, v)
     where jsonb_typeof(v) = 'number'),
  auto as (   -- визит был, а оценку не поставили: всё, что не минус, — плюс
    select -o.id as id, o.master_id as author_id, o.client_id as target_id, c.crit, 1::numeric as v
      from public.orders o, unnest(array['behavior', 'pay']) as c(crit)
     where o.status = 'done' and coalesce(o.outcome, 'came') in ('came', 'late') and o.client_id <> o.master_id
       and not exists (select 1 from public.reviews r where r.order_id = o.id and r.author_id = o.master_id)
    union all
    select -o.id - 1000000000, o.client_id, o.master_id, c.crit, 1
      from public.orders o, unnest(array['quality', 'behavior', 'time', 'clean', 'price']) as c(crit)
     where o.status = 'done' and coalesce(o.outcome, 'came') in ('came', 'late') and o.client_id <> o.master_id
       and not exists (select 1 from public.reviews r where r.order_id = o.id and r.author_id = o.client_id)
    union all   -- пунктуальность клиента — из отметок мастера
    select -o.id - 2000000000, o.master_id, o.client_id, 'punct',
           case o.outcome when 'came' then 1 when 'late' then -0.5 when 'latecancel' then -0.5 else -1 end
      from public.orders o where o.outcome in ('came', 'late', 'noshow', 'latecancel') and o.client_id <> o.master_id),
  s as (select * from man union all select * from auto),
  g as (select avg(v) as mu from man),   -- характер считаем только по оценкам, поставленным руками
  a as (select author_id, avg(v) as mu, count(distinct id) as n from man group by author_id),
  temper as (   -- как другие оценивают поведение автора (вспыльчивость)
    select target_id as author_id, avg(v) as pol from s where crit = 'behavior' group by target_id),
  adj as (
    select s.crit, s.id,
           least(1, greatest(-1, case when s.id > 0 and a.n >= 5 then s.v - 0.5 * (a.mu - g.mu) else s.v end)) as v,   -- снимаем половину привычного перекоса автора
           (case when t.pol is not null and t.pol < 0 then greatest(0.5, 1 + t.pol / 2) else 1 end)
             * (case when s.id < 0 then 0.5 else 1 end) as w   -- автоматическое (не оценили, пунктуальность по отметкам) — вдвое легче поставленного руками
      from s left join a using (author_id) cross join g left join temper t using (author_id)
     where s.target_id = p),
  per as (select crit, sum(v * w) / (sum(w) + 2) as score, count(*)::int as n from adj group by crit),
  vis as (select id, sum(v * w) / sum(w) as v, avg(w) as w from adj group by id),   -- одна оценка (визит) = один голос, сколько бы в ней ни было пунктов
  tot as (select sum(v * w) / (sum(w) + 2) as overall, (select count(*) from vis where id > 0)::int as total from vis)
  select per.crit, round(per.score, 2), per.n, round(tot.overall, 2), tot.total from per cross join tot;
$$;
revoke all on function public.person_rating(uuid) from public;
grant execute on function public.person_rating(uuid) to anon, authenticated;

-- После каждой оценки пересчитываем рейтинг мастера в профиле (шкала смайлика от -5 до +5: итог от -1 до 1, умноженный на 5).
create or replace function public.reviews_rerate() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.target_role = 'master' then
    perform set_config('app.rerate', '1', true);
    update public.profiles set rating = (select round(max(overall) * 5, 1) from public.person_rating(new.target_id)) where id = new.target_id;
  end if;
  return new;
end $$;
drop trigger if exists reviews_rerate on public.reviews;
create trigger reviews_rerate after insert on public.reviews for each row execute function public.reviews_rerate();

-- Рейтинг в профиле меняет только пересчёт по оценкам или администратор (сам себе мастер его не поднимет).
create or replace function public.guard_rating() returns trigger language plpgsql as $$
begin
  if new.rating is distinct from old.rating and auth.uid() is not null
     and coalesce(current_setting('app.rerate', true), '') <> '1' and not public.is_admin() then
    new.rating := old.rating;
  end if;
  return new;
end $$;
drop trigger if exists guard_rating on public.profiles;
create trigger guard_rating before update on public.profiles for each row execute function public.guard_rating();
