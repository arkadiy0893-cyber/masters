-- Тестовая база: профили, услуги, заказы, сообщения
-- Вставить целиком в Supabase → SQL Editor → Run

-- 1. Профили (каждый пользователь может быть и клиентом, и мастером)
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  phone text,
  city text,
  is_master boolean not null default false,
  created_at timestamptz not null default now()
);

-- 2. Услуги мастера
create table public.services (
  id bigint generated always as identity primary key,
  master_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  description text,
  price numeric(10,2),
  duration_min int,
  created_at timestamptz not null default now()
);

-- 3. Заказы (клиент записывается к мастеру)
create table public.orders (
  id bigint generated always as identity primary key,
  client_id uuid not null references public.profiles(id) on delete cascade,
  master_id uuid not null references public.profiles(id) on delete cascade,
  service_id bigint references public.services(id) on delete set null,
  scheduled_at timestamptz,
  status text not null default 'new'
    check (status in ('new','confirmed','done','cancelled')),
  note text,
  created_at timestamptz not null default now()
);

-- 4. Сообщения внутри заказа
create table public.messages (
  id bigint generated always as identity primary key,
  order_id bigint not null references public.orders(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now()
);

-- Защита: включаем RLS везде
alter table public.profiles enable row level security;
alter table public.services enable row level security;
alter table public.orders   enable row level security;
alter table public.messages enable row level security;

-- Профили: видят все вошедшие, менять можно только свой
create policy "profiles read"   on public.profiles for select to authenticated using (true);
create policy "profiles insert" on public.profiles for insert to authenticated with check (id = auth.uid());
create policy "profiles update" on public.profiles for update to authenticated using (id = auth.uid());

-- Услуги: видят все, менять может только сам мастер
create policy "services read"  on public.services for select to authenticated using (true);
create policy "services write" on public.services for all to authenticated
  using (master_id = auth.uid()) with check (master_id = auth.uid());

-- Заказы: видят только клиент и мастер этого заказа
create policy "orders read" on public.orders for select to authenticated
  using (auth.uid() in (client_id, master_id));
create policy "orders create" on public.orders for insert to authenticated
  with check (client_id = auth.uid());
create policy "orders update" on public.orders for update to authenticated
  using (auth.uid() in (client_id, master_id));

-- Сообщения: читать и писать могут только участники заказа
create policy "messages read" on public.messages for select to authenticated
  using (exists (select 1 from public.orders o
                 where o.id = order_id and auth.uid() in (o.client_id, o.master_id)));
create policy "messages send" on public.messages for insert to authenticated
  with check (sender_id = auth.uid() and exists (
    select 1 from public.orders o
    where o.id = order_id and auth.uid() in (o.client_id, o.master_id)));

-- Профиль создаётся автоматически при регистрации
create function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'display_name', new.email));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Сообщения приходят сразу, без перезагрузки страницы
alter publication supabase_realtime add table public.messages;
alter publication supabase_realtime add table public.orders;
