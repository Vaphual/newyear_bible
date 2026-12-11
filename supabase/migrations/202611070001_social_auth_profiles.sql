-- OAuth providers may omit individual first and last names.
-- Keep existing profile constraints and let members edit these defaults later.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.profiles(id,first_name,last_name,email,preferred_language)
 values (
  new.id,
  left(coalesce(nullif(trim(new.raw_user_meta_data->>'first_name'),''),nullif(trim(new.raw_user_meta_data->>'given_name'),''),nullif(trim(new.raw_user_meta_data->>'full_name'),''),'Member'),80),
  left(coalesce(nullif(trim(new.raw_user_meta_data->>'last_name'),''),nullif(trim(new.raw_user_meta_data->>'family_name'),''),'—'),80),
  coalesce(new.email,''),
  case when new.raw_user_meta_data->>'preferred_language' in ('en','zom','my') then new.raw_user_meta_data->>'preferred_language' else 'en' end
 );
 return new;
end;$$;
revoke all on function public.handle_new_user() from public,anon;
