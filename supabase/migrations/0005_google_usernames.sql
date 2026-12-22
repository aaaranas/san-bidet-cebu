-- Names for people who sign in with Google. Safe to run more than once.
--
-- Google supplies no username, so handle_new_user() fell back to the part of
-- the email address before the @. Usernames are public, so that published most
-- of someone's address. Use their first name instead, or "user".

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_first text := split_part(
    trim(coalesce(v_meta ->> 'given_name', v_meta ->> 'full_name', v_meta ->> 'name', '')),
    ' ', 1
  );
begin
  -- Some providers put an email address in "name".
  if v_first like '%@%' then
    v_first := '';
  end if;

  insert into public.profiles (id, username, email)
  values (
    new.id,
    public.unique_username(
      coalesce(
        nullif(trim(v_meta ->> 'username'), ''),
        nullif(left(regexp_replace(lower(v_first), '[^[:alnum:]_.]', '', 'g'), 24), ''),
        'user'
      ),
      new.id
    ),
    new.email
  )
  on conflict (id) do nothing;
  return new;
exception
  -- A profile is not worth failing a signup over.
  when others then
    return new;
end;
$$;
