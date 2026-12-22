-- SanBidet Cebu — GIS, opening hours, amenities, freshness and tighter trust
--
-- Run after 0003. Idempotent: safe to re-run.
--
-- What it adds:
--   1. PostGIS: a spatial index, metre-accurate proximity search, and a view
--      QGIS / ArcGIS can connect to as a live layer.
--   2. Structured opening hours, so the app can answer "is it open now?".
--   3. Amenities, including step-free access.
--   4. "Still here" confirmations, so stale listings are visible as stale.
--   5. Contributors can fix and resubmit, or withdraw, what they submitted.
-- What it fixes:
--   6. A contributor could insert a row with a forged rating.
--   7. Any signed-in user could upload any file type and size to storage.

create extension if not exists postgis with schema extensions;

-- PostGIS may live in `extensions` (Supabase default) or `public`.
set search_path = public, extensions;

-- ---------------------------------------------------------------------------
-- 1. New columns
-- ---------------------------------------------------------------------------

alter table public.bidets
  add column if not exists open_24h          boolean not null default false,
  add column if not exists opens_at          time,
  add column if not exists closes_at         time,
  add column if not exists amenities         text[] not null default '{}',
  add column if not exists confirm_count     integer not null default 0,
  add column if not exists last_confirmed_at timestamptz;

-- NOT VALID: enforced for new and changed rows without failing on old ones.
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'bidets_in_cebu') then
    alter table public.bidets add constraint bidets_in_cebu check (
      latitude between 9.35 and 11.45 and longitude between 123.25 and 124.60
    ) not valid;
  end if;

  if not exists (select 1 from pg_constraint where conname = 'bidets_text_lengths') then
    alter table public.bidets add constraint bidets_text_lengths check (
      char_length(trim(place_name)) between 2 and 120
      and char_length(floor) <= 200
      and char_length(coalesce(hours_note, '')) <= 200
      and char_length(coalesce(fee_note, '')) <= 100
    ) not valid;
  end if;

  if not exists (select 1 from pg_constraint where conname = 'bidets_amenities_known') then
    alter table public.bidets add constraint bidets_amenities_known check (
      amenities <@ array['step_free', 'soap', 'tissue', 'lock', 'baby_change', 'shower']
    ) not valid;
  end if;

  -- Half a schedule cannot be evaluated.
  if not exists (select 1 from pg_constraint where conname = 'bidets_hours_paired') then
    alter table public.bidets add constraint bidets_hours_paired check (
      (opens_at is null) = (closes_at is null)
    ) not valid;
  end if;
end
$$;

-- ---------------------------------------------------------------------------
-- 2. Spatial index and proximity
-- ---------------------------------------------------------------------------

-- An expression index rather than a generated column: `bidets` is in the
-- realtime publication with REPLICA IDENTITY FULL, and newer Postgres versions
-- reject updates to such tables when they hold an unpublished generated column.
create index if not exists bidets_geog_idx on public.bidets
  using gist ((st_setsrid(st_makepoint(longitude, latitude), 4326)::geography));

create or replace function public.bidets_near(
  p_lat      double precision,
  p_lng      double precision,
  p_radius_m double precision default 120
)
returns table (
  id         uuid,
  place_name text,
  floor      text,
  type       text,
  status     text,
  distance_m double precision
)
language sql
stable
security definer
set search_path = public, extensions
as $$
  with origin as (
    select st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography as g
  )
  select b.id, b.place_name, b.floor, b.type, b.status,
         st_distance(
           st_setsrid(st_makepoint(b.longitude, b.latitude), 4326)::geography,
           origin.g
         ) as distance_m
  from public.bidets b, origin
  where st_dwithin(
          st_setsrid(st_makepoint(b.longitude, b.latitude), 4326)::geography,
          origin.g,
          -- This runs as its owner, so cap how much one call can reveal.
          least(p_radius_m, 500)
        )
    and b.status <> 'rejected'
  order by distance_m
  limit 5;
$$;

grant execute on function public.bidets_near(double precision, double precision, double precision)
  to anon, authenticated;

-- A live layer for desktop GIS: in QGIS, Layer > Add PostGIS Layer, pick
-- `bidets_gis`. security_invoker keeps row level security in force.
create or replace view public.bidets_gis
with (security_invoker = true) as
select b.id, b.place_name, b.floor, b.type, b.access_type, b.fee_note,
       b.open_24h, b.opens_at, b.closes_at, b.amenities,
       b.rating, b.rating_count, b.confirm_count, b.last_confirmed_at,
       b.created_at,
       st_setsrid(st_makepoint(b.longitude, b.latitude), 4326)::geometry(Point, 4326) as geom
from public.bidets b
where b.status = 'approved';

grant select on public.bidets_gis to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Server-owned columns
-- ---------------------------------------------------------------------------

-- Row level security decides WHICH rows a person may write, not which columns.
-- Without this a contributor could submit a listing already rated 5.0 by 999
-- people. SECURITY INVOKER on purpose: direct API writes run as
-- `authenticated`, while the app's own definer functions run as their owner
-- and are therefore let through.
create or replace function public.guard_bidet_write()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_user not in ('anon', 'authenticated') or public.is_admin() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.rating               := 0;
    new.rating_count         := 0;
    new.cleanliness_rating   := 0;
    new.pressure_rating      := 0;
    new.accessibility_rating := 0;
    new.privacy_rating       := 0;
    new.confirm_count        := 0;
    new.last_confirmed_at    := null;
    new.created_at           := now();
  else
    new.id                   := old.id;
    new.submitted_by         := old.submitted_by;
    new.rating               := old.rating;
    new.rating_count         := old.rating_count;
    new.cleanliness_rating   := old.cleanliness_rating;
    new.pressure_rating      := old.pressure_rating;
    new.accessibility_rating := old.accessibility_rating;
    new.privacy_rating       := old.privacy_rating;
    new.confirm_count        := old.confirm_count;
    new.last_confirmed_at    := old.last_confirmed_at;
    new.created_at           := old.created_at;
  end if;

  -- Whatever a contributor writes goes (back) into the queue.
  new.status           := 'pending';
  new.rejection_reason := null;
  new.reviewed_by      := null;
  new.reviewed_at      := null;
  return new;
end;
$$;

drop trigger if exists guard_bidet_write on public.bidets;
create trigger guard_bidet_write
  before insert or update on public.bidets
  for each row execute function public.guard_bidet_write();

-- ---------------------------------------------------------------------------
-- 4. Fix, resubmit or withdraw your own submission
-- ---------------------------------------------------------------------------

-- Never once it is approved: published listings change only through moderation.
drop policy if exists bidets_update_own_unpublished on public.bidets;
create policy bidets_update_own_unpublished on public.bidets
  for update to authenticated
  using (submitted_by = auth.uid() and status in ('pending', 'rejected'))
  with check (submitted_by = auth.uid() and status = 'pending');

drop policy if exists bidets_delete_own_unpublished on public.bidets;
create policy bidets_delete_own_unpublished on public.bidets
  for delete to authenticated
  using (submitted_by = auth.uid() and status in ('pending', 'rejected'));

-- ---------------------------------------------------------------------------
-- 5. "Still here and working"
-- ---------------------------------------------------------------------------

create table if not exists public.bidet_confirmations (
  bidet_id     uuid not null references public.bidets (id) on delete cascade,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  confirmed_at timestamptz not null default now(),
  primary key (bidet_id, user_id)
);

alter table public.bidet_confirmations enable row level security;

drop policy if exists confirmations_select_own_or_admin on public.bidet_confirmations;
create policy confirmations_select_own_or_admin on public.bidet_confirmations
  for select using (user_id = auth.uid() or public.is_admin());

create or replace function public.confirm_bidet(p_bidet_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'You must be signed in to confirm a bidet.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.bidets where id = p_bidet_id and status = 'approved') then
    raise exception 'Only published bidets can be confirmed.' using errcode = 'P0001';
  end if;

  insert into public.bidet_confirmations (bidet_id, user_id)
  values (p_bidet_id, auth.uid())
  on conflict (bidet_id, user_id) do update set confirmed_at = now();

  update public.bidets b
  set confirm_count = c.n, last_confirmed_at = c.latest
  from (
    select count(*) as n, max(confirmed_at) as latest
    from public.bidet_confirmations where bidet_id = p_bidet_id
  ) c
  where b.id = p_bidet_id;
end;
$$;

revoke execute on function public.confirm_bidet(uuid) from public, anon;
grant execute on function public.confirm_bidet(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Moderation
-- ---------------------------------------------------------------------------

-- Taking a listing down settles whatever was reported about it.
create or replace function public.reject_bidet(p_bidet_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Only a moderator can reject a submission.' using errcode = '42501';
  end if;

  update public.bidets
  set status           = 'rejected',
      rejection_reason = nullif(trim(p_reason), ''),
      reviewed_by      = auth.uid(),
      reviewed_at      = now()
  where id = p_bidet_id;

  update public.bidet_reports set resolved = true
  where bidet_id = p_bidet_id and not resolved;
end;
$$;

-- A report cannot arrive already closed.
drop policy if exists reports_insert_signed_in on public.bidet_reports;
create policy reports_insert_signed_in on public.bidet_reports
  for insert to authenticated
  with check (user_id = auth.uid() and not resolved);

-- ---------------------------------------------------------------------------
-- 7. Storage
-- ---------------------------------------------------------------------------

update storage.buckets
set file_size_limit    = 5 * 1024 * 1024,
    allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'image/heic']
where id = 'bidet-images';

-- Uploads go in a folder named after the uploader.
drop policy if exists bidet_images_write on storage.objects;
create policy bidet_images_write on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'bidet-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

reset search_path;
