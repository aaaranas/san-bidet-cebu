-- Written reviews, "helpful" votes and the community page.
-- Safe to run more than once. Needs 0001, 0003 and 0004.
--
-- Scores still count straight away. A comment is public text next to someone's
-- username, so like a new bidet it waits for a moderator.

alter table public.bidet_ratings
  add column if not exists id uuid not null default gen_random_uuid(),
  add column if not exists comment text,
  add column if not exists comment_status text not null default 'pending',
  add column if not exists commented_at timestamptz;

create unique index if not exists bidet_ratings_id_idx on public.bidet_ratings (id);
create index if not exists bidet_ratings_comments_idx
  on public.bidet_ratings (comment_status, commented_at desc) where comment is not null;

alter table public.bidet_ratings
  drop constraint if exists bidet_ratings_comment_length,
  drop constraint if exists bidet_ratings_comment_status;
alter table public.bidet_ratings
  add constraint bidet_ratings_comment_length
    check (comment is null or char_length(comment) between 3 and 500),
  add constraint bidet_ratings_comment_status
    check (comment_status in ('pending', 'approved', 'rejected'));

-- Rating with a comment -------------------------------------------------------
-- Wraps the existing function, which keeps the averages, rather than adding an
-- overload of the same name that older app versions could not tell apart.
create or replace function public.submit_bidet_review(
  p_bidet_id      uuid,
  p_cleanliness   numeric,
  p_pressure      numeric,
  p_accessibility numeric,
  p_privacy       numeric,
  p_comment       text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_comment text := nullif(trim(p_comment), '');
begin
  if auth.uid() is null then
    raise exception 'You must be signed in to rate a bidet.' using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.bidets where id = p_bidet_id and status = 'approved'
  ) then
    raise exception 'Only published bidets can be reviewed.' using errcode = '42501';
  end if;

  perform public.submit_bidet_rating(
    p_bidet_id, p_cleanliness, p_pressure, p_accessibility, p_privacy);

  -- An unchanged comment keeps its approval. A new one is checked again, and
  -- loses the votes that were given to different words.
  delete from public.review_votes v
  using public.bidet_ratings r
  where v.review_id = r.id
    and r.bidet_id = p_bidet_id and r.user_id = auth.uid()
    and r.comment is distinct from v_comment;

  update public.bidet_ratings
  set comment = v_comment, comment_status = 'pending', commented_at = now()
  where bidet_id = p_bidet_id and user_id = auth.uid()
    and comment is distinct from v_comment;
end;
$$;

-- Helpful votes ---------------------------------------------------------------
create table if not exists public.review_votes (
  review_id  uuid not null references public.bidet_ratings (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (review_id, user_id)
);

-- Who voted is private. The totals come out through list_reviews().
alter table public.review_votes enable row level security;

create or replace function public.set_review_helpful(p_review_id uuid, p_helpful boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'You must be signed in to vote.' using errcode = '42501';
  end if;
  if not p_helpful then
    delete from public.review_votes
    where review_id = p_review_id and user_id = auth.uid();
    return;
  end if;
  if not exists (
    select 1 from public.bidet_ratings
    where id = p_review_id and comment is not null
      and comment_status = 'approved' and user_id <> auth.uid()
  ) then
    raise exception 'You cannot vote on this review.' using errcode = '42501';
  end if;
  insert into public.review_votes (review_id, user_id)
  values (p_review_id, auth.uid())
  on conflict do nothing;
end;
$$;

-- Reading ---------------------------------------------------------------------
-- bidet_ratings stays readable only by its author and admins. This hands out
-- approved comments, without user ids. Ratings with no comment are never
-- listed: people gave those before reviews were public.
create or replace function public.list_reviews(
  p_bidet_id uuid default null,
  p_status   text default 'approved',
  p_limit    integer default 50
)
returns table (
  id uuid, bidet_id uuid, place_name text, username text, comment text,
  cleanliness double precision, pressure double precision,
  accessibility double precision, privacy double precision,
  commented_at timestamptz, helpful_count bigint, helpful_by_me boolean, is_mine boolean
)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if p_status is distinct from 'approved' and not public.is_admin() then
    raise exception 'Only moderators can do that.' using errcode = '42501';
  end if;
  return query
  select r.id, r.bidet_id, b.place_name::text, p.username::text, r.comment,
         r.cleanliness::double precision, r.pressure::double precision,
         r.accessibility::double precision, r.privacy::double precision,
         r.commented_at,
         (select count(*) from public.review_votes v where v.review_id = r.id),
         exists (select 1 from public.review_votes v
                 where v.review_id = r.id and v.user_id = auth.uid()),
         coalesce(r.user_id = auth.uid(), false)
  from public.bidet_ratings r
  join public.bidets b on b.id = r.bidet_id and b.status = 'approved'
  left join public.profiles p on p.id = r.user_id
  where r.comment is not null
    and r.comment_status = p_status
    and (p_bidet_id is null or r.bidet_id = p_bidet_id)
  order by r.commented_at desc
  limit least(greatest(p_limit, 1), 100);
end;
$$;

-- Counts only what is already public: published bidets and approved reviews.
create or replace function public.top_contributors()
returns table (username text, bidets bigint, reviews bigint)
language sql
stable
security definer
set search_path = public
as $$
  select p.username::text, coalesce(b.n, 0), coalesce(r.n, 0)
  from public.profiles p
  left join (
    select submitted_by, count(*) as n from public.bidets
    where status = 'approved' group by submitted_by
  ) b on b.submitted_by = p.id
  left join (
    select user_id, count(*) as n from public.bidet_ratings
    where comment is not null and comment_status = 'approved' group by user_id
  ) r on r.user_id = p.id
  where p.username is not null and coalesce(b.n, 0) + coalesce(r.n, 0) > 0
  -- Finding a bidet is worth more than describing one.
  order by coalesce(b.n, 0) * 3 + coalesce(r.n, 0) desc, p.username
  limit 5;
$$;

-- Moderation ------------------------------------------------------------------
-- Takes the text that was judged: if the author changed it meanwhile, nothing
-- unseen gets published.
create or replace function public.moderate_review(
  p_review_id uuid, p_comment text, p_approve boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Only moderators can do that.' using errcode = '42501';
  end if;
  update public.bidet_ratings
  set comment_status = case when p_approve then 'approved' else 'rejected' end
  where id = p_review_id and comment = p_comment;
  if not found then
    raise exception 'That comment has changed. Refresh and look again.';
  end if;
end;
$$;

revoke execute on function
  public.submit_bidet_review(uuid, numeric, numeric, numeric, numeric, text),
  public.set_review_helpful(uuid, boolean),
  public.moderate_review(uuid, text, boolean)
from public, anon;
grant execute on function
  public.submit_bidet_review(uuid, numeric, numeric, numeric, numeric, text),
  public.set_review_helpful(uuid, boolean),
  public.moderate_review(uuid, text, boolean)
to authenticated;
grant execute on function
  public.list_reviews(uuid, text, integer), public.top_contributors()
to anon, authenticated;
