-- Wishly: run this file in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.wishlists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  created_at timestamptz not null default now()
);

create table if not exists public.wishes (
  id uuid primary key default gen_random_uuid(),
  wishlist_id uuid not null references public.wishlists(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 100),
  description text not null default '',
  price numeric(12,2),
  currency text not null default '€',
  category text not null default 'Другое',
  priority text not null default 'normal' check (priority in ('low','normal','high')),
  product_url text,
  image_url text,
  created_at timestamptz not null default now()
);

create index if not exists wishlists_user_id_idx on public.wishlists(user_id);
create index if not exists wishes_wishlist_id_idx on public.wishes(wishlist_id);

alter table public.wishlists enable row level security;
alter table public.wishes enable row level security;

drop policy if exists "Owners manage their wishlists" on public.wishlists;
create policy "Owners manage their wishlists" on public.wishlists
for all to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "Owners manage their wishes" on public.wishes;
create policy "Owners manage their wishes" on public.wishes
for all to authenticated using (
  auth.uid() = user_id and exists (
    select 1 from public.wishlists w where w.id = wishlist_id and w.user_id = auth.uid()
  )
) with check (
  auth.uid() = user_id and exists (
    select 1 from public.wishlists w where w.id = wishlist_id and w.user_id = auth.uid()
  )
);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('wish-images', 'wish-images', false, 5242880, array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do update
set public = false,
    file_size_limit = 5242880,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Users upload their wish images" on storage.objects;
create policy "Users upload their wish images" on storage.objects
for insert to authenticated with check (
  bucket_id = 'wish-images' and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Users read their wish images" on storage.objects;
create policy "Users read their wish images" on storage.objects
for select to authenticated using (
  bucket_id = 'wish-images' and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Users update their wish images" on storage.objects;
create policy "Users update their wish images" on storage.objects
for update to authenticated using (
  bucket_id = 'wish-images' and (storage.foldername(name))[1] = auth.uid()::text
) with check (
  bucket_id = 'wish-images' and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Users delete their wish images" on storage.objects;
create policy "Users delete their wish images" on storage.objects
for delete to authenticated using (
  bucket_id = 'wish-images' and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Wish images are public" on storage.objects;
