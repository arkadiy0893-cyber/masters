-- Пакет обновлений №9 — копится. Пока НЕ выполнять (пакеты до update-8 включительно отправлены 6 декабря).
-- Сюда дописываются новые SQL-строки, пока Аркадий не скажет «закидываем пакет».

-- «Очистить историю» (6 декабря): с какого момента человек очистил переписку у себя.
-- Сообщения до этого момента ему больше не показываем; у собеседника всё остаётся.
alter table public.chat_reads add column if not exists cleared_at timestamptz;

-- Удаление сообщений (6 декабря).
-- «Удалить у всех»: своё сообщение отправитель может удалить совсем.
drop policy if exists "messages delete own" on public.messages;
create policy "messages delete own" on public.messages for delete to authenticated using (sender_id = auth.uid());
-- «Удалить у меня»: сообщение просто скрывается у этого человека, у собеседника остаётся.
create table if not exists public.message_hidden (
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  message_id bigint not null references public.messages(id) on delete cascade,
  primary key (user_id, message_id)
);
alter table public.message_hidden enable row level security;
drop policy if exists "message hidden own" on public.message_hidden;
create policy "message hidden own" on public.message_hidden for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Контакты мастера (7 декабря, по отзыву): WhatsApp и почта рядом с телефоном. Видны только вошедшим, как и телефон.
alter table public.contacts add column if not exists whatsapp text;
alter table public.contacts add column if not exists email text;
