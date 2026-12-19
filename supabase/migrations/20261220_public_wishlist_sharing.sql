-- Public wishlist sharing by unguessable token.
-- The exposed RPC returns only fields intended for public display.
-- The underlying lookup and storage predicate live in the non-exposed private schema.

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated;

alter table public.wishlists
  add column if not exists share_token text;

create unique index if not exists wishlists_share_token_unique
  on public.wishlists (share_token)
  where share_token is not null;

create or replace function private.get_shared_wishlist(p_token text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select pg_catalog.jsonb_build_object(
    'id', l.id,
    'name', l.name,
    'wishes', coalesce((
      select pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'id', w.id,
          'name', w.name,
          'description', w.description,
          'price', w.price,
          'currency', w.currency,
          'category', w.category,
          'priority', w.priority,
          'product_url', w.product_url,
          'image_url', w.image_url,
          'created_at', w.created_at
        ) order by w.created_at
      )
      from public.wishes w
      where w.wishlist_id = l.id
    ), '[]'::jsonb)
  )
  from public.wishlists l
  where l.share_token = p_token
    and p_token is not null
  limit 1;
$$;

revoke all on function private.get_shared_wishlist(text) from public;
grant execute on function private.get_shared_wishlist(text) to anon, authenticated;

create or replace function public.get_shared_wishlist(p_token text)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select private.get_shared_wishlist(p_token);
$$;

revoke all on function public.get_shared_wishlist(text) from public;
grant execute on function public.get_shared_wishlist(text) to anon, authenticated;

create or replace function private.is_shared_wish_image(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.wishes w
    join public.wishlists l on l.id = w.wishlist_id
    where w.image_url = object_name
      and l.share_token is not null
  );
$$;

revoke all on function private.is_shared_wish_image(text) from public;
grant execute on function private.is_shared_wish_image(text) to anon, authenticated;

drop policy if exists "Public can read images in shared wishlists" on storage.objects;
create policy "Public can read images in shared wishlists"
on storage.objects
for select
to anon, authenticated
using (
  bucket_id = 'wish-images'
  and private.is_shared_wish_image(name)
);

notify pgrst, 'reload schema';
