-- Requires 202612120001_chosen_language_assignment.sql.
-- Each language owns an independent list; references/excerpts need not match.
begin;
alter table public.bible_verses add column if not exists catalog_language text;
alter table public.bible_verses drop constraint if exists bible_verses_catalog_language_check;
alter table public.bible_verses add constraint bible_verses_catalog_language_check check (catalog_language in ('en','mm','zm'));
alter table public.bible_verses drop constraint if exists bible_verses_reference_year_key;
create unique index if not exists catalog_reference_per_language
 on public.bible_verses(reference,year,catalog_language) where catalog_language is not null;
-- Retain legacy rows and all assigned snapshots, but retire the old merged pool.
-- Upload and review the new per-language catalogs before activating them.
update public.bible_verses set active=false where catalog_language is null;

create or replace function public.admin_import_verses(records jsonb)
returns integer language plpgsql security definer set search_path='' as $$
declare r jsonb; l text; stored_language text; n integer:=0;
begin
 if not public.is_admin() then raise exception 'Administrator access required'; end if;
 if jsonb_typeof(records) is distinct from 'array' then raise exception 'Upload an array of single-language verse records.'; end if;
 if jsonb_array_length(records)>1000 then raise exception 'Upload at most 1,000 verses at a time.'; end if;
 if exists(select 1 from jsonb_array_elements(records) x group by x->>'id' having count(*)>1)
 or exists(select 1 from jsonb_array_elements(records) x group by x->>'language',lower(trim(x->>'reference')) having count(*)>1)
 then raise exception 'Duplicate verse IDs or language references in upload.'; end if;
 -- Serialize imports and keep assignment/import lock ordering consistent.
 lock table public.bible_verses in exclusive mode;
 lock table public.verse_translations in exclusive mode;
 for r in select * from jsonb_array_elements(records) loop
  l:=r->>'language';
  if l is null or l not in ('en','mm','zm') then raise exception 'Each record needs language en, mm, or zm. Use the single-language import template.'; end if;
  stored_language:=case l when 'mm' then 'my' when 'zm' then 'zom' else 'en' end;
  if coalesce(r->>'id','') !~ '^[A-Z0-9-]{3,80}$' or left(r->>'id',3)<>upper(l)||'-'
  or length(trim(coalesce(r->>'reference','')))=0 then raise exception 'Invalid verse ID or missing reference. Prefix the ID with EN-, MM-, or ZM-.'; end if;
  if length(trim(coalesce(r->>'text','')))=0 or length(trim(coalesce(r->>'highlight','')))=0 or length(trim(coalesce(r->>'source','')))=0
  then raise exception 'Missing approved text, highlight, or translation source for %',r->>'id'; end if;
  if position(lower(r->>'highlight') in lower(r->>'text'))=0 then raise exception 'Highlighted phrase must be from the verse text: %',r->>'id'; end if;
  if exists(select 1 from public.bible_verses where id=r->>'id' and catalog_language is distinct from l)
  then raise exception 'Verse ID belongs to another catalog: %',r->>'id'; end if;
  if exists(select 1 from public.bible_verses where catalog_language=l and year=2027 and lower(trim(reference))=lower(trim(r->>'reference')) and id<>r->>'id')
  then raise exception 'Duplicate reference in % catalog: %',l,r->>'reference'; end if;
  insert into public.bible_verses(id,reference,year,active,catalog_language)
  values(r->>'id',trim(r->>'reference'),2027,false,l)
  on conflict(id) do update set reference=excluded.reference,active=false;
  insert into public.verse_translations(verse_id,language_code,full_text,highlighted_phrase,translation_source,reference)
  values(r->>'id',stored_language,r->>'text',r->>'highlight',r->>'source',trim(r->>'reference'))
  on conflict(verse_id,language_code) do update set full_text=excluded.full_text,highlighted_phrase=excluded.highlighted_phrase,translation_source=excluded.translation_source,reference=excluded.reference;
  n:=n+1;
 end loop;
 return n;
end;$$;

create or replace function public.admin_set_active(verse_key text,enabled boolean)
returns void language plpgsql security definer set search_path='' as $$
declare l text; stored_language text;
begin
 if not public.is_admin() then raise exception 'Administrator access required'; end if;
 select catalog_language into l from public.bible_verses where id=verse_key;
 if not found then raise exception 'Verse not found'; end if;
 if enabled then
  if l is null then raise exception 'Legacy merged catalog is retired. Import the independent language catalogs.'; end if;
  stored_language:=case l when 'mm' then 'my' when 'zm' then 'zom' else 'en' end;
  if not exists(select 1 from public.verse_translations where verse_id=verse_key and language_code=stored_language)
  then raise exception 'An approved translation for the catalog language is required before activation.'; end if;
 end if;
 update public.bible_verses set active=enabled where id=verse_key;
end;$$;

create or replace function public.admin_catalog()
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not public.is_admin() then raise exception 'Administrator access required'; end if;
 return coalesce((select jsonb_agg(x order by x->>'language',x->>'reference') from (
  select jsonb_build_object('id',v.id,'reference',v.reference,'language',v.catalog_language,'active',v.active,
   'assigned_count',(select count(*) from public.verse_assignments a where a.verse_id=v.id),
   'translations',(select jsonb_object_agg(t.language_code,to_jsonb(t)) from public.verse_translations t where t.verse_id=v.id)) x
  from public.bible_verses v) q),'[]'::jsonb);
end;$$;

create or replace function public.assign_verse_2027(chosen_language text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare member_id uuid:=auth.uid(); existing public.verse_assignments; chosen public.bible_verses;
 selected_translation public.verse_translations; stored_language text;
begin
 if member_id is null then raise exception 'Please log in to receive your verse.'; end if;
 if not exists(select 1 from auth.users where id=member_id and email_confirmed_at is not null) then raise exception 'Please verify your email first.'; end if;
 if chosen_language is null or chosen_language not in ('en','mm','zm') then raise exception 'Choose English, Myanmar, or Zomi before receiving your verse.'; end if;
 perform pg_advisory_xact_lock(hashtextextended(member_id::text || ':2027',0));
 select * into existing from public.verse_assignments where user_id=member_id and year=2027;
 if found then return to_jsonb(existing); end if;
 stored_language:=case chosen_language when 'mm' then 'my' when 'zm' then 'zom' else 'en' end;
 lock table public.bible_verses in share mode;
 lock table public.verse_translations in share mode;
 select v.* into chosen from public.bible_verses v
 where v.active and v.year=2027 and v.catalog_language=chosen_language
 and exists(select 1 from public.verse_translations t where t.verse_id=v.id and t.language_code=stored_language)
 order by random() limit 1;
 if not found then raise exception 'The church is preparing the 2027 verse collection in your chosen language. Please check back soon.'; end if;
 select * into strict selected_translation from public.verse_translations where verse_id=chosen.id and language_code=stored_language;
 insert into public.verse_assignments(user_id,verse_id,year,reference_snapshot,translations_snapshot,language_code)
 values(member_id,chosen.id,2027,chosen.reference,
  jsonb_build_object(chosen_language,jsonb_build_object('full_text',selected_translation.full_text,
   'highlighted_phrase',selected_translation.highlighted_phrase,'translation_source',selected_translation.translation_source,
   'reference',coalesce(selected_translation.reference,chosen.reference))),chosen_language)
 returning * into existing;
 return to_jsonb(existing);
end;$$;
revoke all on function public.admin_import_verses(jsonb),public.admin_set_active(text,boolean),public.admin_catalog(),public.assign_verse_2027(text) from public,anon;
grant execute on function public.admin_import_verses(jsonb),public.admin_set_active(text,boolean),public.admin_catalog(),public.assign_verse_2027(text) to authenticated;
commit;
