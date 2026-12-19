alter table public.wishes
  add column if not exists status text not null default 'wanted',
  add column if not exists is_favorite boolean not null default false;

alter table public.wishes
  drop constraint if exists wishes_status_check;

alter table public.wishes
  add constraint wishes_status_check
  check (status in ('wanted', 'planned', 'received'));

notify pgrst, 'reload schema';
