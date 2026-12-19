alter table public.wishlists
  add column if not exists cover_url text;

notify pgrst, 'reload schema';
