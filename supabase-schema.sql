-- AI Tools Hub 3.0 database schema for Supabase
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  role text not null default 'user' check (role in ('user','admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.tools (
  id text primary key,
  name text not null,
  maker text not null,
  category text not null,
  icon text default '✦',
  description text not null,
  url text not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.favorites (
  user_id uuid not null references auth.users(id) on delete cascade,
  tool_id text not null references public.tools(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, tool_id)
);

alter table public.profiles enable row level security;
alter table public.tools enable row level security;
alter table public.favorites enable row level security;

drop policy if exists "Profiles readable by owner" on public.profiles;
create policy "Profiles readable by owner" on public.profiles
for select to authenticated using (auth.uid() = id);

drop policy if exists "Public can read tools" on public.tools;
create policy "Public can read tools" on public.tools
for select to anon, authenticated using (true);

drop policy if exists "Admins can insert tools" on public.tools;
create policy "Admins can insert tools" on public.tools
for insert to authenticated with check (
  exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
);

drop policy if exists "Admins can update tools" on public.tools;
create policy "Admins can update tools" on public.tools
for update to authenticated using (
  exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
) with check (
  exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
);

drop policy if exists "Admins can delete tools" on public.tools;
create policy "Admins can delete tools" on public.tools
for delete to authenticated using (
  exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
);

drop policy if exists "Users manage own favorites" on public.favorites;
create policy "Users manage own favorites" on public.favorites
for all to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Create a profile automatically for every new signup.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles (id, email, role)
  values (new.id, new.email, 'user')
  on conflict (id) do update set email = excluded.email;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

-- After creating your own account, promote only that account to admin in
-- Supabase SQL Editor using its exact auth.users UUID:
-- update public.profiles set role = 'admin' where id = 'YOUR-USER-UUID';
