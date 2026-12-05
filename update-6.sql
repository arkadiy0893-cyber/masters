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
