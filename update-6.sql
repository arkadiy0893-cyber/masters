-- Пакет обновлений №6 — копится. Пока НЕ выполнять.
-- Всё, что до него (tables, update-1 … update-5, check), уже выполнено в Supabase 5 декабря 2026.
-- Сюда дописываются все новые SQL-строки, пока Аркадий не скажет «закидываем пакет»;
-- тогда файл выполняется целиком (он должен оставаться безопасным для повторного запуска).

-- Запись клиентов мастером (5 декабря): мастер сам записывает клиента, который ему уже писал.
alter table public.orders add column if not exists title text;            -- название услуги, если её нет в «Услугах»
alter table public.orders add column if not exists price numeric(10,2);   -- цена этой записи
alter table public.orders add column if not exists duration_min int;      -- длительность, мин
drop policy if exists "orders create by master" on public.orders;
create policy "orders create by master" on public.orders for insert to authenticated
  with check (master_id = auth.uid() and client_id <> auth.uid()
    and exists (select 1 from public.orders o where o.master_id = auth.uid() and o.client_id = orders.client_id));

-- Постоянные клиенты записываются сами (5 декабря).
-- Итог визита: пришёл / опоздал / не пришёл — влияет только на пунктуальность клиента.
alter table public.orders add column if not exists outcome text;
alter table public.orders drop constraint if exists orders_outcome_check;
alter table public.orders add constraint orders_outcome_check check (outcome is null or outcome in ('came', 'late', 'noshow', 'latecancel'));

-- Кому мастер разрешил записываться без согласования.
create table if not exists public.trusted_clients (
  master_id uuid not null references public.profiles(id) on delete cascade,
  client_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (master_id, client_id));
alter table public.trusted_clients enable row level security;
drop policy if exists "master manages trusted" on public.trusted_clients;
create policy "master manages trusted" on public.trusted_clients for all to authenticated
  using (master_id = auth.uid()) with check (master_id = auth.uid() and client_id <> auth.uid());
drop policy if exists "client sees own trust" on public.trusted_clients;
create policy "client sees own trust" on public.trusted_clients for select to authenticated using (client_id = auth.uid());

-- Сам записаться (сразу «подтверждено») может только доверенный клиент; остальные — заявкой, её подтверждает мастер.
create or replace function public.guard_self_booking() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.client_id = auth.uid() and new.master_id <> auth.uid() then
    if new.status <> 'new' and not exists (select 1 from public.trusted_clients t where t.master_id = new.master_id and t.client_id = new.client_id) then
      new.status := 'new';
    end if;
    new.outcome := null;   -- итог визита ставит только мастер
  end if;
  return new;
end $$;
drop trigger if exists guard_self_booking on public.orders;
create trigger guard_self_booking before insert on public.orders for each row execute function public.guard_self_booking();

-- Клиент не может сам поставить себе «пришёл»: итог визита меняет только мастер.
-- Отмена клиентом: раньше срока мастера (часов до визита, design.hours.cancelH, по умолчанию 3) — без последствий,
-- позже — «поздняя отмена» (влияет только на пунктуальность; мастер может простить, сняв отметку).
create or replace function public.guard_outcome() returns trigger language plpgsql security definer set search_path = public as $$
declare h numeric;
begin
  if auth.uid() is distinct from old.master_id then
    new.outcome := old.outcome;
    if new.status = 'cancelled' and old.status <> 'cancelled' and auth.uid() = old.client_id and old.scheduled_at is not null then
      select coalesce(nullif(design->'hours'->>'cancelH', '')::numeric, 3) into h from public.profiles where id = old.master_id;
      new.outcome := case when now() > old.scheduled_at - make_interval(mins => (coalesce(h, 3) * 60)::int) then 'latecancel' else null end;
    end if;
  end if;
  return new;
end $$;
drop trigger if exists guard_outcome on public.orders;
create trigger guard_outcome before update on public.orders for each row execute function public.guard_outcome();

-- Занятые окна мастера: только время, без имён и услуг.
create or replace function public.busy_slots(m uuid, d_from timestamptz, d_to timestamptz)
returns table(starts timestamptz, mins int) language sql stable security definer set search_path = public as $$
  select o.scheduled_at, coalesce(o.duration_min, s.duration_min, 60)
    from public.orders o left join public.services s on s.id = o.service_id
   where o.master_id = m and o.status in ('new', 'confirmed') and o.scheduled_at >= d_from and o.scheduled_at < d_to;
$$;
revoke all on function public.busy_slots(uuid, timestamptz, timestamptz) from public;
grant execute on function public.busy_slots(uuid, timestamptz, timestamptz) to authenticated;

-- Надёжность клиента: визиты, опоздания, неявки, поздние отмены (по всем мастерам; только числа).
drop function if exists public.client_stats(uuid);
create or replace function public.client_stats(c uuid)
returns table(visits int, late int, noshow int, latecancel int) language sql stable security definer set search_path = public as $$
  select count(*) filter (where outcome in ('came', 'late'))::int,
         count(*) filter (where outcome = 'late')::int,
         count(*) filter (where outcome = 'noshow')::int,
         count(*) filter (where outcome = 'latecancel')::int
    from public.orders where client_id = c;
$$;
revoke all on function public.client_stats(uuid) from public;
grant execute on function public.client_stats(uuid) to authenticated;
