import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { PGlite } from '@electric-sql/pglite';

test('one permanent draw in the chosen language, including legacy assignment preservation', async () => {
  const db = new PGlite();
  const ids = Array.from({length:7},(_,i)=>`11111111-1111-4111-8111-${String(i+1).padStart(12,'0')}`);
  const login = async id => {
    await db.exec('reset role');
    await db.query("select set_config('request.jwt.claim.sub',$1,false)",[id]);
    await db.exec('set role authenticated');
  };
  try {
    await db.exec(`create role anon;create role authenticated;create schema auth;create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,raw_user_meta_data jsonb);create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;grant usage on schema auth to authenticated,anon;grant execute on function auth.uid() to authenticated,anon;`);
    for (const file of ['202610300001_initial.sql','202611070001_social_auth_profiles.sql']) await db.exec(await readFile(new URL('../supabase/migrations/'+file,import.meta.url),'utf8'));
    for (const [index,id] of ids.entries()) await db.query('insert into auth.users values($1,$2,$3,$4)',[id,`fixture${index}@example.com`,index===6?null:new Date().toISOString(),JSON.stringify({first_name:'Test',last_name:'Member',preferred_language:index===0?'my':'en'})]);
    await db.query('insert into public.admin_users values($1)',[ids[0]]);
    await login(ids[0]);
    const catalog=['PSA-023-001','PSA-023-002'].map((id,i)=>{
      const item={id,reference:`Psalm 23:${i+1}`};
      for(const language of ['en','my','zom']) Object.assign(item,{[language+'_text']:`Approved ${language} fixture ${i}`,[language+'_highlight']:'fixture',[language+'_source']:'Test fixture'});
      return item;
    });
    await db.query('select public.admin_import_verses($1)',[JSON.stringify(catalog)]);
    for(const record of catalog)await db.query('select public.admin_set_active($1,true)',[record.id]);
    const before=(await db.query('select public.assign_verse_2027() as a')).rows[0].a;
    await login(ids[5]);
    const missingProfileBefore=(await db.query('select public.assign_verse_2027() as a')).rows[0].a;
    await db.exec('reset role');
    await db.query('delete from public.profiles where id=$1',[ids[5]]);
    await db.exec(await readFile(new URL('../supabase/migrations/202612120001_chosen_language_assignment.sql',import.meta.url),'utf8'));
    const missingProfileAfter=(await db.query('select * from public.verse_assignments where user_id=$1',[ids[5]])).rows[0];
    assert.equal(missingProfileAfter.language_code,'en');
    assert.equal(missingProfileAfter.verse_id,missingProfileBefore.verse_id);
    assert.deepEqual(missingProfileAfter.translations_snapshot,missingProfileBefore.translations_snapshot);
    assert.equal((await db.query('select count(*)::int as n from public.verse_assignments where language_code is null')).rows[0].n,0);
    await login(ids[0]);
    const legacy=(await db.query('select public.assign_verse_2027() as a')).rows[0].a;
    assert.equal(legacy.language_code,'mm');
    assert.equal(legacy.verse_id,before.verse_id);
    assert.deepEqual(legacy.translations_snapshot,before.translations_snapshot);
    for(const [index,language] of ['en','mm','zm'].entries()){
      await login(ids[index+1]);
      await assert.rejects(db.query('select public.assign_verse_2027()'),/Choose a language/);
      for(const invalid of [null,'','my','zom','fr'])await assert.rejects(db.query('select public.assign_verse_2027($1)',[invalid]),/Choose English/);
      assert.equal((await db.query('select * from public.verse_assignments')).rows.length,0);
      const first=(await db.query('select public.assign_verse_2027($1) as a',[language])).rows[0].a;
      assert.equal(first.language_code,language);
      assert.deepEqual(Object.keys(first.translations_snapshot),[language]);
      assert(first.translations_snapshot[language].full_text.includes(language==='mm'?'my':language==='zm'?'zom':'en'));
      const second=(await db.query('select public.assign_verse_2027($1) as a',[language==='en'?'mm':'en'])).rows[0].a;
      assert.deepEqual(second,first,'Another language request cannot redraw or change the selected language');
      await db.query("update public.profiles set preferred_language='zom'");
      assert.deepEqual((await db.query('select public.assign_verse_2027() as a')).rows[0].a,first);
    }
    await login(ids[4]);
    const concurrent=await Promise.all(['mm','zm','en','mm'].map(language=>db.query('select public.assign_verse_2027($1) as a',[language])));
    assert(concurrent.every(result=>result.rows[0].a.id===concurrent[0].rows[0].a.id));
    assert(concurrent.every(result=>result.rows[0].a.language_code==='mm'));
    assert.equal((await db.query('select * from public.verse_assignments')).rows.length,1);
    await login(ids[6]);
    await assert.rejects(db.query("select public.assign_verse_2027('mm')"),/verify your email/);
    await db.exec('reset role');
    // Retrying the migration must preserve choices already made by members.
    await db.exec(await readFile(new URL('../supabase/migrations/202612120001_chosen_language_assignment.sql',import.meta.url),'utf8'));
    assert.equal((await db.query('select language_code from public.verse_assignments where user_id=$1',[ids[4]])).rows[0].language_code,'mm');
    await assert.rejects(db.query("update public.verse_assignments set language_code='en' where user_id=$1",[ids[4]]),/permanent/);
    await assert.rejects(db.query('delete from public.verse_assignments where user_id=$1',[ids[4]]),/permanent/);
  } finally {await db.close();}
});
