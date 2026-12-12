-- One draw per member/year, permanently locked to the chosen language.
-- Existing verse IDs and translation snapshots are preserved.
begin;
alter table public.verse_assignments add column if not exists language_code text;
drop trigger if exists immutable_assignment on public.verse_assignments;
-- Update every unclassified assignment, including members without a profile.
-- A join here would skip those rows and leave language_code null.
update public.verse_assignments a
set language_code = coalesce((
 select case when p.preferred_language in ('my','mm') then 'mm'
             when p.preferred_language in ('zom','zm') then 'zm' else 'en' end
 from public.profiles p where p.id = a.user_id
), 'en')
where a.language_code is null;
alter table public.verse_assignments alter column language_code set not null;
alter table public.verse_assignments drop constraint if exists assignment_language_code;
alter table public.verse_assignments add constraint assignment_language_code check (language_code in ('en','mm','zm'));
create trigger immutable_assignment before update or delete on public.verse_assignments
for each row execute function public.deny_assignment_change();

create or replace function public.assign_verse_2027(chosen_language text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 member_id uuid := auth.uid();
 existing public.verse_assignments;
 chosen public.bible_verses;
 selected_translation public.verse_translations;
 stored_language text;
begin
 if member_id is null then raise exception 'Please log in to receive your verse.'; end if;
 if not exists(select 1 from auth.users where id=member_id and email_confirmed_at is not null) then raise exception 'Please verify your email first.'; end if;
 if chosen_language is null or chosen_language not in ('en','mm','zm') then raise exception 'Choose English, Myanmar, or Zomi before receiving your verse.'; end if;
 perform pg_advisory_xact_lock(hashtextextended(member_id::text || ':2027',0));
 select * into existing from public.verse_assignments where user_id=member_id and year=2027;
 -- Retrying or requesting another language can never create another draw.
 if found then return to_jsonb(existing); end if;
 stored_language := case chosen_language when 'mm' then 'my' when 'zm' then 'zom' else 'en' end;
 lock table public.bible_verses in share mode;
 lock table public.verse_translations in share mode;
 select v.* into chosen from public.bible_verses v
 where v.active and v.year=2027
 and exists(select 1 from public.verse_translations t where t.verse_id=v.id and t.language_code=stored_language)
 order by random() limit 1;
 if not found then raise exception 'The church is preparing the 2027 verse collection in your chosen language. Please check back soon.'; end if;
 select * into strict selected_translation from public.verse_translations
 where verse_id=chosen.id and language_code=stored_language;
 insert into public.verse_assignments(user_id,verse_id,year,reference_snapshot,translations_snapshot,language_code)
 values(member_id,chosen.id,2027,chosen.reference,
 jsonb_build_object(chosen_language,jsonb_build_object(
  'full_text',selected_translation.full_text,
  'highlighted_phrase',selected_translation.highlighted_phrase,
  'translation_source',selected_translation.translation_source,
  'reference',coalesce(selected_translation.reference,chosen.reference))),chosen_language)
 returning * into existing;
 return to_jsonb(existing);
end;$$;
revoke all on function public.assign_verse_2027(text) from public,anon;
grant execute on function public.assign_verse_2027(text) to authenticated;

-- Old clients may retrieve their assignment, but cannot draw without choosing.
create or replace function public.assign_verse_2027()
returns jsonb language plpgsql security definer set search_path='' as $$
declare existing public.verse_assignments;
begin
 if auth.uid() is null then raise exception 'Please log in to receive your verse.'; end if;
 if not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Please verify your email first.'; end if;
 select * into existing from public.verse_assignments where user_id=auth.uid() and year=2027;
 if found then return to_jsonb(existing); end if;
 raise exception 'Choose a language before receiving your verse. Please reload the page.';
end;$$;
commit;
