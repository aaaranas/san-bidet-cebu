-- Exercises the migrations as real API roles. Any failed assert aborts.
-- See supabase/tests/run.sh.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'ana@example.com'),
  ('00000000-0000-0000-0000-00000000000b', 'ben@example.com'),
  ('00000000-0000-0000-0000-00000000000c', 'mod@example.com');
update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-00000000000c';

create function pg_temp.act_as(who text) returns void language sql as
$$ select set_config('request.jwt.claim.sub', case when who = '' then '' else '00000000-0000-0000-0000-00000000000' || who end, false) $$;
create function pg_temp.fails(q text) returns boolean language plpgsql as
$$ begin execute q; return false; exception when others then return true; end $$;

-- Ana submits, trying to forge a rating and self-publish.
set role authenticated;
select pg_temp.act_as('a');
insert into bidets (id, place_name, floor, type, latitude, longitude, submitted_by, rating, rating_count, image_url, amenities, opens_at, closes_at)
values ('10000000-0000-0000-0000-000000000001', 'Ayala Center', '2F', 'bidet_seat', 10.3181, 123.9057, auth.uid(), 5, 999, 'http://p', '{step_free}', '10:00', '21:00');
do $$ declare b bidets; begin
  select * into b from bidets where id = '10000000-0000-0000-0000-000000000001';
  assert b.status = 'pending' and b.rating = 0 and b.rating_count = 0, 'rating forged';
  assert b.image_url = 'http://p', 'photo lost';
end $$;
do $$ begin
  assert pg_temp.fails($q$insert into bidets (place_name, floor, type, latitude, longitude, submitted_by) values ('Manila', '1', 'tabo', 14.6, 121, auth.uid())$q$), 'outside Cebu accepted';
  assert pg_temp.fails($q$insert into bidets (place_name, floor, type, latitude, longitude, submitted_by, opens_at) values ('Half', '1', 'tabo', 10.3, 123.9, auth.uid(), '09:00')$q$), 'half a schedule accepted';
  assert pg_temp.fails($q$select approve_bidet('10000000-0000-0000-0000-000000000001')$q$), 'contributor approved own';
  assert pg_temp.fails($q$insert into storage.objects (bucket_id, name) values ('bidet-images', 'someone-else/x.jpg')$q$), 'wrote outside own folder';
end $$;
insert into storage.objects (bucket_id, name) values ('bidet-images', auth.uid() || '/x.jpg');

-- Ben cannot see or touch it, but the duplicate check does find it.
select pg_temp.act_as('b');
do $$ declare n int; begin
  select count(*) into n from bidets; assert n = 0, 'pending row leaked';
  update bidets set place_name = 'hacked'; get diagnostics n = row_count; assert n = 0, 'edited another''s row';
  select count(*) into n from bidets_near(10.3182, 123.9057, 120); assert n = 1, 'duplicate check missed it';
  select count(*) into n from bidets_near(10.3300, 123.9057, 120); assert n = 0, 'duplicate check too wide';
  assert (select distance_m between 10 and 12 from bidets_near(10.3182, 123.9057, 120)), 'distance wrong';
  assert pg_temp.fails($q$select confirm_bidet('10000000-0000-0000-0000-000000000001')$q$), 'confirmed unpublished';
end $$;

-- Moderator rejects; Ana sees why, fixes it, and it returns to the queue.
select pg_temp.act_as('c');
select reject_bidet('10000000-0000-0000-0000-000000000001', 'Wrong floor');
select pg_temp.act_as('a');
do $$ begin assert (select rejection_reason = 'Wrong floor' from bidets), 'reason not visible'; end $$;
update bidets set floor = '3F', status = 'approved', rating = 5;
do $$ begin assert (select status = 'pending' and floor = '3F' and rating = 0 and rejection_reason is null from bidets), 'resubmit wrong'; end $$;

-- Approved: now public and no longer editable by its author.
select pg_temp.act_as('c');
update bidets set place_name = 'Ayala Center Cebu';
select approve_bidet('10000000-0000-0000-0000-000000000001');
select pg_temp.act_as('a');
do $$ declare n int; begin
  update bidets set floor = 'x'; get diagnostics n = row_count; assert n = 0, 'author edited published row';
  delete from bidets; get diagnostics n = row_count; assert n = 0, 'author deleted published row';
end $$;

-- Ratings, confirmations and reports from two people.
select submit_bidet_rating('10000000-0000-0000-0000-000000000001', 5, 5, 5, 5);
select confirm_bidet('10000000-0000-0000-0000-000000000001');
select confirm_bidet('10000000-0000-0000-0000-000000000001');
select pg_temp.act_as('b');
select submit_bidet_rating('10000000-0000-0000-0000-000000000001', 3, 3, 3, 3);
insert into bidet_reports (bidet_id, user_id, kind, note) values ('10000000-0000-0000-0000-000000000001', auth.uid(), 'broken', 'no water');
do $$ begin
  assert (select rating = 4 and rating_count = 2 and confirm_count = 1 and last_confirmed_at is not null from bidets), 'aggregates wrong';
end $$;
select pg_temp.act_as('a');
do $$ begin assert (select count(*) = 0 from bidet_reports), 'report leaked'; end $$;
select pg_temp.act_as('c');
do $$ begin assert (select count(*) = 1 from bidet_reports r join profiles p on p.id = r.user_id), 'moderator cannot read reports'; end $$;

reset role; set role anon; select pg_temp.act_as('');
do $$ begin
  assert (select count(*) = 1 and bool_and(extensions.st_srid(geom) = 4326) from bidets_gis), 'gis view';
end $$;
do $$ begin assert pg_temp.fails($q$select confirm_bidet('10000000-0000-0000-0000-000000000001')$q$), 'anon confirmed'; end $$;

reset role; set role authenticated; select pg_temp.act_as('c');
select reject_bidet('10000000-0000-0000-0000-000000000001', 'Closed down');
do $$ begin assert (select bool_and(resolved) from bidet_reports), 'reports left open'; end $$;

-- Google sign-ups get a public name that gives away nothing about the address.
reset role;
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000e1', 'secret.one@x.test', '{"full_name": "José Rizal"}'),
  ('00000000-0000-0000-0000-0000000000e2', 'secret.two@x.test', '{"full_name": "José Two"}'),
  ('00000000-0000-0000-0000-0000000000e3', 'secret.three@x.test', '{"name": "secret.three@x.test"}'),
  ('00000000-0000-0000-0000-0000000000e4', 'secret.four@x.test', '{"username": "Ana_1"}');
do $$ declare n text[]; begin
  select array_agg(username order by id) into n from profiles where email like 'secret.%';
  assert n[1] = 'josé' and n[2] like 'josé\_%' and n[3] like 'user%' and n[4] = 'Ana_1', n::text;
end $$;
select 'policies: all assertions passed' as result;
