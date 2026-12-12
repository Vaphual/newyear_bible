import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {PGlite} from '@electric-sql/pglite';

test('editorial title correction repairs legacy/canonical cards without changing assignments or scripture', async()=>{
 const db=new PGlite();
 const ids=Array.from({length:4},(_,i)=>`33333333-3333-4333-8333-${String(i+1).padStart(12,'0')}`);
 const sql=name=>readFile(new URL('../supabase/migrations/'+name,import.meta.url),'utf8');
 const login=async id=>{await db.exec('reset role');await db.query("select set_config('request.jwt.claim.sub',$1,false)",[id]);await db.exec('set role authenticated');};
 try{
  await db.exec(`create role anon;create role authenticated;create schema auth;create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,raw_user_meta_data jsonb);create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;grant usage on schema auth to authenticated,anon;grant execute on function auth.uid() to authenticated,anon;`);
  await db.exec(await sql('202610300001_initial.sql'));
  await db.exec(await sql('202611070001_social_auth_profiles.sql'));
  for(const [i,id] of ids.entries())await db.query('insert into auth.users values($1,$2,now(),$3)',[id,`fixture${i}@example.com`,JSON.stringify({first_name:'Test',last_name:'Member'})]);
  await db.query('insert into public.admin_users values($1)',[ids[0]]);
  const source={};for(const language of ['en','mm','zm'])source[language]=JSON.parse(await readFile(new URL('../data/catalog-'+language+'.json',import.meta.url),'utf8'))[0];
  await login(ids[0]);
  const old={id:'GEN-012-002',reference:'Genesis 12:2'};
  for(const [language,stored] of [['en','en'],['mm','my'],['zm','zom']])Object.assign(old,{[stored+'_text']:source[language].text,[stored+'_highlight']:source[language].text,[stored+'_source']:source[language].source,[stored+'_reference']:source[language].reference});
  await db.query('select public.admin_import_verses($1)',[JSON.stringify([old])]);await db.query('select public.admin_set_active($1,true)',[old.id]);
  await db.query('select public.assign_verse_2027()');
  await db.exec('reset role');
  await db.exec(await sql('202612120001_chosen_language_assignment.sql'));
  await db.exec(await sql('202612120002_independent_language_catalogs.sql'));
  await login(ids[0]);
  await db.query('select public.admin_import_verses($1)',[JSON.stringify(Object.values(source).map(row=>({...row,highlight:row.text})))]);
  for(const row of Object.values(source))await db.query('select public.admin_set_active($1,true)',[row.id]);
  for(const [i,language] of ['en','mm','zm'].entries()){
   await login(ids[i+1]);await db.query('select public.assign_verse_2027($1)',[language]);
  }
  await db.exec('reset role');
  const before=(await db.query('select * from public.verse_assignments order by user_id')).rows;
  const correctionSql=await sql('202612120003_editorial_emphasis_titles.sql');
  // SQL Editor may execute statements in separate transactions. The repair must
  // carry its own approved data and restore the trigger in the same statement.
  const correctionBlock=correctionSql.slice(correctionSql.indexOf('do $correct_emphasis$'),correctionSql.indexOf('$correct_emphasis$;')+'$correct_emphasis$;'.length);
  assert.doesNotMatch(correctionBlock,/pg_temp\.|create temporary table/i);
  await db.exec(correctionBlock);
  await assert.rejects(db.query("update public.verse_assignments set reference_snapshot='Changed'"),/permanent/);
  await db.exec(correctionSql);
  const after=(await db.query('select * from public.verse_assignments order by user_id')).rows;
  assert.equal(after.length,before.length);
  for(const [i,row] of after.entries()){
   assert.deepEqual({...row,translations_snapshot:undefined},{...before[i],translations_snapshot:undefined});
   assert.deepEqual(Object.keys(row.translations_snapshot).sort(),Object.keys(before[i].translations_snapshot).sort());
   for(const [key,translation] of Object.entries(row.translations_snapshot)){
    const language=key==='my'?'mm':key==='zom'?'zm':key;
    assert.equal(translation.highlighted_phrase,source[language].highlight);
    assert.notEqual(translation.highlighted_phrase,translation.full_text);
    assert.deepEqual({...translation,highlighted_phrase:undefined},{...before[i].translations_snapshot[key],highlighted_phrase:undefined});
   }
  }
  for(const translation of (await db.query('select * from public.verse_translations')).rows){
   const language=translation.language_code==='my'?'mm':translation.language_code==='zom'?'zm':'en';
   assert.equal(translation.highlighted_phrase,source[language].highlight);
  }
  await assert.rejects(db.query("update public.verse_assignments set reference_snapshot='Changed'"),/permanent/);
  await db.exec(await sql('202612120003_editorial_emphasis_titles.sql'));
  assert.deepEqual((await db.query('select * from public.verse_assignments order by user_id')).rows,after,'Retry must be harmless');
  await login(ids[0]);
  await db.query('select public.admin_import_verses($1)',[JSON.stringify([source.mm])]);
  await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([{...source.mm,highlight:'x'.repeat(201)}])]),/Emphasis title/);
  await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([{...source.en,highlight:source.en.text}])]),/instead of repeating the full verse/);
  await login(ids[2]);
  const reread=(await db.query("select public.assign_verse_2027('zm') as a")).rows[0].a;
  assert.equal(reread.id,after[2].id);assert.equal(reread.language_code,'mm');
  assert.equal(reread.translations_snapshot.mm.highlighted_phrase,source.mm.highlight);
 }finally{await db.close();}
});
