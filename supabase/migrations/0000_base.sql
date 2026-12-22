-- SanBidet Cebu — base table
--
-- Run first. Every later migration alters `bidets`, but nothing in the repo
-- ever created it, so a fresh project could not be set up from source. On an
-- existing project this is a no-op.

create extension if not exists "pgcrypto";

create table if not exists public.bidets (
  id         uuid primary key default gen_random_uuid(),
  place_name text not null,
  floor      text not null default '',
  type       text not null default 'spray_hose',
  latitude   double precision not null,
  longitude  double precision not null,
  status     text not null default 'pending',
  created_at timestamptz not null default now()
);
