create table if not exists public.foods (
  id integer generated always as identity primary key,
  name text not null,
  aliases text,
  category text not null,
  thumbnail_url text,
  spoilage_signs_json text not null default '[]',
  overnight_out_policy text not null default 'check_storage'
    check (overnight_out_policy in ('discard', 'intact_produce', 'check_storage')),
  created_at timestamptz not null default now()
);

create index if not exists foods_name_idx on public.foods (name);
create index if not exists foods_category_idx on public.foods (category);

create table if not exists public.preservation_methods (
  id integer generated always as identity primary key,
  food_id integer not null references public.foods(id) on delete cascade,
  method_label text not null,
  storage_zone text not null,
  shelf_life_text text not null,
  min_hours integer not null check (min_hours >= 0),
  max_hours integer not null check (max_hours > 0),
  source_reference text,
  is_default boolean not null default false,
  steps_json text not null default '[]',
  created_at timestamptz not null default now(),
  check (min_hours <= max_hours)
);

create index if not exists preservation_methods_food_id_idx
  on public.preservation_methods (food_id);

create table if not exists public.stored_items (
  id integer generated always as identity primary key,
  device_id varchar(64) not null,
  food_id integer not null references public.foods(id),
  method_id integer not null references public.preservation_methods(id),
  initial_condition text not null
    check (initial_condition in ('fresh', 'room_temp_few_hours', 'overnight_out')),
  package_expiry date,
  stored_at timestamptz not null default now(),
  estimated_expiry timestamptz not null,
  status text not null default 'safe'
    check (status in ('safe', 'use_soon', 'expired', 'consumed', 'discarded')),
  priority_alert boolean not null default false,
  xp_awarded boolean not null default false
);

create index if not exists stored_items_device_id_idx
  on public.stored_items (device_id);
create index if not exists stored_items_status_idx
  on public.stored_items (status);

create table if not exists public.task_completions (
  id integer generated always as identity primary key,
  device_id varchar(64) not null,
  food_id integer not null references public.foods(id),
  method_id integer not null references public.preservation_methods(id),
  xp_awarded integer not null,
  completed_at timestamptz not null default now(),
  unique (device_id, food_id, method_id)
);

create index if not exists task_completions_device_id_idx
  on public.task_completions (device_id);

alter table public.foods enable row level security;
alter table public.preservation_methods enable row level security;
alter table public.stored_items enable row level security;
alter table public.task_completions enable row level security;

create policy "Public can read food guides"
  on public.foods
  for select
  to anon, authenticated
  using (true);

create policy "Public can read preservation methods"
  on public.preservation_methods
  for select
  to anon, authenticated
  using (true);
