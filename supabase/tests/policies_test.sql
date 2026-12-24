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

-- Reviews: scores count at once, words wait for a moderator.
reset role; set role authenticated; select pg_temp.act_as('b');
select submit_bidet_review('10000000-0000-0000-0000-000000000001', 5, 5, 5, 5, '  Strong hose, bring tissue ');
do $$ begin
  assert (select count(*) = 0 from list_reviews()), 'unapproved comment is public';
  assert (select comment = 'Strong hose, bring tissue' and comment_status = 'pending' from bidet_ratings), 'author cannot see own';
  assert pg_temp.fails($q$select * from list_reviews(null, 'pending')$q$), 'member read the queue';
  assert pg_temp.fails($q$select * from list_reviews(null, null)$q$), 'member read the queue with null';
  assert pg_temp.fails($q$select moderate_review((select id from bidet_ratings), 'Strong hose, bring tissue', true)$q$), 'member approved';
  assert pg_temp.fails($q$update bidet_ratings set comment_status = 'approved'; select 1/(select count(*) from bidet_ratings where comment_status = 'approved')$q$), 'direct approval';
  assert pg_temp.fails($q$select submit_bidet_review('10000000-0000-0000-0000-000000000001', 5, 5, 5, 5, repeat('x', 501))$q$), 'endless comment';
end $$;
select pg_temp.act_as('c');
do $$ begin
  assert pg_temp.fails($q$select moderate_review((select id from list_reviews(null, 'pending')), 'other words', true)$q$), 'approved text nobody read';
end $$;
select moderate_review(id, comment, true) from list_reviews(null, 'pending');
select pg_temp.act_as('b');
do $$ begin
  assert (select is_mine and username is not null and pressure = 5 from list_reviews('10000000-0000-0000-0000-000000000001')), 'approved comment missing';
  assert pg_temp.fails($q$select set_review_helpful((select id from list_reviews()), true)$q$), 'voted for own review';
end $$;
select pg_temp.act_as('a');
select set_review_helpful(id, true) from list_reviews();
select set_review_helpful(id, true) from list_reviews();
do $$ begin
  assert (select helpful_count = 1 and helpful_by_me and not is_mine from list_reviews()), 'vote wrong';
  assert (select count(*) = 0 from review_votes), 'votes readable';
end $$;
-- Same words, new score: still approved. New words: back to the queue.
select pg_temp.act_as('b');
select submit_bidet_review('10000000-0000-0000-0000-000000000001', 4, 4, 4, 4, 'Strong hose, bring tissue');
do $$ begin assert (select helpful_count = 1 and pressure = 4 from list_reviews()), 'approval lost'; end $$;
reset role; set role anon; select pg_temp.act_as('');
do $$ begin
  assert (select not is_mine and not helpful_by_me from list_reviews()), 'anon cannot read';
  assert (select count(*) = 2 from top_contributors()), 'contributors';
  assert pg_temp.fails($q$select set_review_helpful((select id from list_reviews()), true)$q$), 'anon voted';
end $$;
reset role; set role authenticated; select pg_temp.act_as('b');
select submit_bidet_review('10000000-0000-0000-0000-000000000001', 4, 4, 4, 4, 'Changed words');
do $$ begin assert (select count(*) = 0 from list_reviews()), 'edited comment still public'; end $$;
select submit_bidet_review('10000000-0000-0000-0000-000000000001', 4, 4, 4, 4, '');
do $$ begin assert (select comment is null from bidet_ratings), 'comment not removed'; end $$;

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
