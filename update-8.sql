-- Пакет обновлений №8 — копится. Пока НЕ выполнять (пакеты до update-7 включительно выполнены 6 декабря).
-- Сюда дописываются новые SQL-строки, пока Аркадий не скажет «закидываем пакет».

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
