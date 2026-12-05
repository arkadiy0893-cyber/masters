-- Обновление 2: гости без входа видят мастеров, их услуги, фото работ и сторис
-- Supabase → SQL Editor → New query → вставить → Run
create policy "guests see masters" on public.profiles for select to anon using (is_master);
create policy "guests see services" on public.services for select to anon using (true);
create policy "guests see works" on public.works for select to anon using (true);
create policy "guests see stories" on public.stories for select to anon using (true);
