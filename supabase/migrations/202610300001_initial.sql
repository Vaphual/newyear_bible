-- Run in a fresh Supabase project as postgres. Never expose a service-role key.
create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 first_name text not null check (length(trim(first_name)) between 1 and 80),
 last_name text not null check (length(trim(last_name)) between 1 and 80),
 email text not null, preferred_language text not null default 'en' check(preferred_language in ('en','zom','my')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.admin_users(user_id uuid primary key references auth.users(id) on delete cascade);
create table public.bible_verses(id text primary key,reference text not null,year int not null check(year=2027),active boolean not null default false,created_at timestamptz not null default now(),unique(reference,year));
create table public.verse_translations(id uuid primary key default gen_random_uuid(),verse_id text not null references public.bible_verses(id) on delete restrict,language_code text not null check(language_code in ('en','zom','my')),full_text text not null check(length(trim(full_text))>0),highlighted_phrase text not null check(length(trim(highlighted_phrase))>0),translation_source text not null check(length(trim(translation_source))>0),reference text,unique(verse_id,language_code));
create table public.verse_assignments(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete restrict,verse_id text not null references public.bible_verses(id) on delete restrict,year int not null check(year=2027),assigned_at timestamptz not null default now(),reference_snapshot text not null,translations_snapshot jsonb not null,unique(user_id,year));
create index verse_assignment_verse_idx on public.verse_assignments(verse_id);
create index active_verses_idx on public.bible_verses(year) where active;
alter table public.profiles enable row level security;
alter table public.admin_users enable row level security;
alter table public.bible_verses enable row level security;
alter table public.verse_translations enable row level security;
alter table public.verse_assignments enable row level security;
revoke all on public.admin_users,public.bible_verses,public.verse_translations,public.verse_assignments from anon,authenticated;
revoke all on public.profiles from anon,authenticated;
grant select on public.profiles,public.verse_assignments to authenticated;
grant update(first_name,last_name,preferred_language) on public.profiles to authenticated;
create policy own_profile_read on public.profiles for select to authenticated using(id=auth.uid());
create policy own_profile_update on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy own_assignment_read on public.verse_assignments for select to authenticated using(user_id=auth.uid());
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.profiles(id,first_name,last_name,email,preferred_language) values(new.id,trim(new.raw_user_meta_data->>'first_name'),trim(new.raw_user_meta_data->>'last_name'),new.email,coalesce(new.raw_user_meta_data->>'preferred_language','en'));
 return new;
end;$$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();
create function public.touch_profile() returns trigger language plpgsql set search_path='' as $$ begin new.updated_at=now();return new;end;$$;
create trigger profile_updated before update on public.profiles for each row execute function public.touch_profile();
create function public.is_admin() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.admin_users where user_id=auth.uid()); $$;
create function public.assign_verse_2027() returns jsonb language plpgsql security definer set search_path='' as $$
declare member_id uuid:=auth.uid(); existing public.verse_assignments; chosen public.bible_verses; translations jsonb;
begin
 if member_id is null then raise exception 'Please log in to receive your verse.'; end if;
 if not exists(select 1 from auth.users where id=member_id and email_confirmed_at is not null) then raise exception 'Please verify your email first.';end if;
 -- A per-member transaction lock serializes simultaneous first requests.
 perform pg_advisory_xact_lock(hashtextextended(member_id::text || ':2027',0));
 select * into existing from public.verse_assignments where user_id=member_id and year=2027;
 if found then return to_jsonb(existing);end if;
 -- Lock catalog rows against concurrent administrator edits until snapshot is complete.
 lock table public.bible_verses in share mode;
 lock table public.verse_translations in share mode;
 select v.* into chosen from public.bible_verses v where v.active and v.year=2027 and (select count(*) from public.verse_translations t where t.verse_id=v.id)=3 order by random() limit 1;
 if not found then raise exception 'The church is preparing the 2027 verse collection. Please check back soon.';end if;
 select jsonb_object_agg(language_code,jsonb_build_object('full_text',full_text,'highlighted_phrase',highlighted_phrase,'translation_source',translation_source,'reference',coalesce(reference,chosen.reference))) into translations from public.verse_translations where verse_id=chosen.id;
 insert into public.verse_assignments(user_id,verse_id,year,reference_snapshot,translations_snapshot) values(member_id,chosen.id,2027,chosen.reference,translations) returning * into existing;
 return to_jsonb(existing);
end;$$;
-- Defense in depth: assignments are append-only, including for ordinary administrators.
create function public.deny_assignment_change() returns trigger language plpgsql set search_path='' as $$ begin raise exception 'Yearly assignments are permanent and cannot be changed or removed.';end;$$;
create trigger immutable_assignment before update or delete on public.verse_assignments for each row execute function public.deny_assignment_change();
create function public.admin_stats() returns jsonb language plpgsql security definer set search_path='' as $$ begin
 if not public.is_admin() then raise exception 'Administrator access required';end if;
 return jsonb_build_object('registered_members',(select count(*) from public.profiles),'verses_assigned',(select count(*) from public.verse_assignments where year=2027),'unassigned_members',(select count(*) from public.profiles p where not exists(select 1 from public.verse_assignments a where a.user_id=p.id and a.year=2027)));
end;$$;
create function public.admin_catalog() returns jsonb language plpgsql security definer set search_path='' as $$ begin
 if not public.is_admin() then raise exception 'Administrator access required';end if;
 return coalesce((select jsonb_agg(x order by x->>'reference') from (select jsonb_build_object('id',v.id,'reference',v.reference,'active',v.active,'assigned_count',(select count(*) from public.verse_assignments a where a.verse_id=v.id),'translations',(select jsonb_object_agg(t.language_code,to_jsonb(t)) from public.verse_translations t where t.verse_id=v.id)) x from public.bible_verses v) q),'[]'::jsonb);
end;$$;
create function public.admin_set_active(verse_key text,enabled boolean) returns void language plpgsql security definer set search_path='' as $$ begin
 if not public.is_admin() then raise exception 'Administrator access required';end if;
 if enabled and (select count(*) from public.verse_translations where verse_id=verse_key)<>3 then raise exception 'All three approved translations are required before activation.';end if;
 update public.bible_verses set active=enabled where id=verse_key;
 if not found then raise exception 'Verse not found';end if;
end;$$;
-- Flat import records: one row per verse with en_*, zom_*, my_* columns.
create function public.admin_import_verses(records jsonb) returns integer language plpgsql security definer set search_path='' as $$
declare r jsonb;l text;n integer:=0;
begin
 if not public.is_admin() then raise exception 'Administrator access required';end if;
 if jsonb_typeof(records)<>'array' then raise exception 'Upload an array of verse records.';end if;
 if jsonb_array_length(records)>1000 then raise exception 'Upload at most 1,000 verses at a time.';end if;
 if exists(select 1 from jsonb_array_elements(records) x group by lower(trim(x->>'reference')) having count(*)>1) or exists(select 1 from jsonb_array_elements(records) x group by x->>'id' having count(*)>1) then raise exception 'Duplicate verse IDs or references in upload.';end if;
 for r in select * from jsonb_array_elements(records) loop
 if coalesce(r->>'id','') !~ '^[A-Z0-9-]{3,80}$' or length(trim(coalesce(r->>'reference','')))=0 then raise exception 'Invalid verse ID or missing reference.';end if;
 if exists(select 1 from public.bible_verses where lower(trim(reference))=lower(trim(r->>'reference')) and id<>r->>'id') then raise exception 'Duplicate reference: %',r->>'reference';end if;
 foreach l in array array['en','zom','my'] loop
 if length(trim(coalesce(r->>(l||'_text'),'')))=0 or length(trim(coalesce(r->>(l||'_highlight'),'')))=0 or length(trim(coalesce(r->>(l||'_source'),'')))=0 then raise exception 'Missing approved text, highlight, or translation source for % in %',l,r->>'id';end if;
 -- A highlight must appear in its approved verse text, case-insensitively.
 if position(lower(r->>(l||'_highlight')) in lower(r->>(l||'_text')))=0 then raise exception 'Highlighted phrase must be from the verse text: %, %',r->>'id',l;end if;
 end loop;
 insert into public.bible_verses(id,reference,year,active) values(r->>'id',trim(r->>'reference'),2027,false) on conflict(id) do update set reference=excluded.reference,active=false;
 foreach l in array array['en','zom','my'] loop
 insert into public.verse_translations(verse_id,language_code,full_text,highlighted_phrase,translation_source,reference) values(r->>'id',l,r->>(l||'_text'),r->>(l||'_highlight'),r->>(l||'_source'),nullif(r->>(l||'_reference'),'')) on conflict(verse_id,language_code) do update set full_text=excluded.full_text,highlighted_phrase=excluded.highlighted_phrase,translation_source=excluded.translation_source,reference=excluded.reference;
 end loop;n:=n+1;
 end loop;return n;
end;$$;
revoke all on function public.handle_new_user(),public.touch_profile(),public.deny_assignment_change(),public.is_admin(),public.assign_verse_2027(),public.admin_stats(),public.admin_catalog(),public.admin_set_active(text,boolean),public.admin_import_verses(jsonb) from public,anon;
grant execute on function public.is_admin(),public.assign_verse_2027(),public.admin_stats(),public.admin_catalog(),public.admin_set_active(text,boolean),public.admin_import_verses(jsonb) to authenticated;
