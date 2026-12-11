import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {PGlite} from '@electric-sql/pglite';
const member='11111111-1111-4111-8111-111111111111',admin='22222222-2222-4222-8222-222222222222';
test('database security, immutable snapshots, and assignment idempotence',async t=>{
 const db=new PGlite();
 await db.exec(`create role anon;create role authenticated;create schema auth;create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,raw_user_meta_data jsonb);create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;grant usage on schema auth to authenticated,anon;grant execute on function auth.uid() to authenticated,anon;`);
 await db.exec(await readFile(new URL('../supabase/migrations/202610300001_initial.sql',import.meta.url),'utf8'));
 const login=async id=>{await db.exec(`reset role;select set_config('request.jwt.claim.sub','${id}',false);set role authenticated;`)};
 const record={id:'PSA-023-001',reference:'Psalm 23:1'};
 for(const l of ['en','zom','my'])Object.assign(record,{[l+'_text']:`approved fixture ${l}`,[l+'_highlight']:'fixture',[l+'_source']:'test data only'});
 await db.query(`insert into auth.users values($1,'member@example.com',now(),' {"first_name":"Member","last_name":"One"}'),($2,'admin@example.com',now(),'{"first_name":"Admin","last_name":"One"}')`,[member,admin]);
 await db.query('insert into public.admin_users values($1)',[admin]);
 await t.test('ordinary members cannot access administration or assign without catalog',async()=>{await login(member);await assert.rejects(db.query('select public.admin_stats()'),/Administrator/);await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([record])]),/Administrator/);await assert.rejects(db.query('select public.assign_verse_2027()'),/preparing/);await assert.rejects(db.query('select * from public.admin_users'),/permission denied/);});
 await t.test('imports reject duplicates, missing translations and invented highlights',async()=>{await login(admin);await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([record,record])]),/Duplicate/);await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([{...record,my_text:''}])]),/Missing/);await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([{...record,my_highlight:'invented'}])]),/Highlighted/);await db.query('select public.admin_import_verses($1)',[JSON.stringify([record])]);await db.query("select public.admin_set_active('PSA-023-001',true)");});
 let original;
 await t.test('simultaneous requests return one stored assignment',async()=>{await login(member);const results=await Promise.all(Array.from({length:8},()=>db.query('select public.assign_verse_2027() as assignment')));original=results[0].rows[0].assignment;assert(results.every(r=>r.rows[0].assignment.id===original.id));assert.equal((await db.query('select * from public.verse_assignments')).rows.length,1);});
 await t.test('RLS and column privileges restrict member access',async()=>{assert.equal((await db.query('select * from public.profiles')).rows.length,1);await assert.rejects(db.query("update public.profiles set email='other@example.com'"),/permission denied/);await assert.rejects(db.query("insert into public.verse_assignments(user_id,verse_id,year,reference_snapshot,translations_snapshot) values($1,'PSA-023-001',2027,'x','{}')",[member]),/permission denied/);await assert.rejects(db.query('delete from public.verse_assignments'),/permission denied/);await db.query("update public.profiles set preferred_language='my'");assert.equal((await db.query('select public.assign_verse_2027() as a')).rows[0].a.id,original.id);});
 await t.test('catalog edits and logout cannot alter assigned translation snapshots',async()=>{await login(admin);await db.query('select public.admin_import_verses($1)',[JSON.stringify([{...record,en_text:'changed fixture'}])]);await login(member);const result=(await db.query('select public.assign_verse_2027() as a')).rows[0].a;assert.deepEqual(result,original);await login(admin);assert.equal((await db.query('select * from public.verse_assignments')).rows.length,0);const stats=(await db.query('select public.admin_stats() as s')).rows[0].s;assert.equal(stats.verses_assigned,1);assert.equal(stats.unassigned_members,1);});
 await t.test('even direct owner updates and deletes hit immutability guard',async()=>{await db.exec('reset role');await assert.rejects(db.query("update public.verse_assignments set reference_snapshot='changed'"),/permanent/);await assert.rejects(db.query('delete from public.verse_assignments'),/permanent/);});
 await t.test('anonymous and unverified users cannot assign',async()=>{await db.exec("reset role;select set_config('request.jwt.claim.sub','',false);set role anon;");await assert.rejects(db.query('select public.assign_verse_2027()'),/permission denied/);await db.exec('reset role');await db.query('update auth.users set email_confirmed_at=null where id=$1',[admin]);await login(admin);await assert.rejects(db.query('select public.assign_verse_2027()'),/verify your email/);});
 await db.close();
});


test('social auth profiles accept Google and Facebook metadata',async()=>{
 const db=new PGlite();
 try {
  await db.exec(`create role anon;create schema auth;create table auth.users(id uuid primary key,email text,raw_user_meta_data jsonb);create table public.profiles(id uuid primary key,first_name text not null check(length(trim(first_name)) between 1 and 80),last_name text not null check(length(trim(last_name)) between 1 and 80),email text not null,preferred_language text not null check(preferred_language in ('en','zom','my')));`);
  await db.exec(await readFile(new URL('../supabase/migrations/202611070001_social_auth_profiles.sql',import.meta.url),'utf8'));
  await db.exec('create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user()');
  for(const [metadata,first,last,language] of [
   [{given_name:'Google',family_name:'Member'},'Google','Member','en'],
   [{},'Member','—','en'],
   [{first_name:'Email',last_name:'Member',preferred_language:'my'},'Email','Member','my'],
   [{full_name:'Facebook Member',preferred_language:'invalid'},'Facebook Member','—','en'],
   [{given_name:'x'.repeat(100),family_name:'  '},'x'.repeat(80),'—','en'],
  ]) {
   const id=crypto.randomUUID();
   await db.query('insert into auth.users values($1,$2,$3)',[id,'member@example.com',JSON.stringify(metadata)]);
   const {rows:[profile]}=await db.query('select * from public.profiles where id=$1',[id]);
   assert.equal(profile.first_name,first);assert.equal(profile.last_name,last);assert.equal(profile.preferred_language,language);
  }
 } finally {await db.close()}
});
