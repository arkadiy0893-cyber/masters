-- Пакет обновлений №8 (6 декабря): реакции на сообщения и счётчик непрочитанных.
-- Выполнить целиком в Supabase: SQL Editor → вставить всё → Run. Можно запускать повторно — ничего не сломается.

-- Реакции на сообщения (6 декабря): {"❤️": [id, id], "👍": [id]}.
alter table public.messages add column if not exists reactions jsonb not null default '{}'::jsonb;
-- Участники переписки могут менять у сообщений только реакции (текст, фото, отправителя — нет).
drop policy if exists "messages react" on public.messages;
create policy "messages react" on public.messages for update to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id and auth.uid() in (o.client_id, o.master_id)))
  with check (exists (select 1 from public.orders o where o.id = order_id and auth.uid() in (o.client_id, o.master_id)));
create or replace function public.guard_message_update() returns trigger language plpgsql as $$
begin
  if auth.uid() is not null then   -- всё, кроме реакций, остаётся как было
    new.order_id := old.order_id; new.sender_id := old.sender_id; new.body := old.body;
    new.image_url := old.image_url; new.audio_url := old.audio_url; new.created_at := old.created_at;
    -- в реакциях свой id можно только добавить или убрать
    if (select bool_or(true) from (
          select e.key, x.v from jsonb_each(coalesce(new.reactions, '{}'::jsonb)) e, jsonb_array_elements_text(e.value) x(v)
          except
          select e.key, x.v from jsonb_each(coalesce(old.reactions, '{}'::jsonb)) e, jsonb_array_elements_text(e.value) x(v)) d
        where d.v <> auth.uid()::text)
       or (select bool_or(true) from (
          select e.key, x.v from jsonb_each(coalesce(old.reactions, '{}'::jsonb)) e, jsonb_array_elements_text(e.value) x(v)
          except
          select e.key, x.v from jsonb_each(coalesce(new.reactions, '{}'::jsonb)) e, jsonb_array_elements_text(e.value) x(v)) d
        where d.v <> auth.uid()::text) then
      new.reactions := old.reactions;
    end if;
  end if;
  return new;
end $$;
drop trigger if exists guard_message_update on public.messages;
create trigger guard_message_update before update on public.messages for each row execute function public.guard_message_update();

-- Прочитанные переписки (6 декабря): до какого момента человек прочитал каждую переписку.
-- По ним считаем «+1» на «Профиль», «Сообщения» и у каждого диалога.
create table if not exists public.chat_reads (
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  order_id bigint not null references public.orders(id) on delete cascade,
  seen_at timestamptz not null default now(),
  primary key (user_id, order_id)
);
alter table public.chat_reads enable row level security;
drop policy if exists "chat reads own" on public.chat_reads;
create policy "chat reads own" on public.chat_reads for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
