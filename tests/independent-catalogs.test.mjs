import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { PGlite } from '@electric-sql/pglite';

test('independent language catalogs preserve document lists and permanent draws', {timeout:30000}, async () => {
  const db=new PGlite();
  const ids=Array.from({length:8},(_,i)=>`22222222-2222-4222-8222-${String(i+1).padStart(12,'0')}`);
  const sql=async name=>readFile(new URL('../supabase/migrations/'+name,import.meta.url),'utf8');
  const login=async id=>{await db.exec('reset role');await db.query("select set_config('request.jwt.claim.sub',$1,false)",[id]);await db.exec('set role authenticated');};
  try {
    await db.exec(`create role anon;create role authenticated;create schema auth;create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,raw_user_meta_data jsonb);create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;grant usage on schema auth to authenticated,anon;grant execute on function auth.uid() to authenticated,anon;`);
    await db.exec(await sql('202610300001_initial.sql'));
    await db.exec(await sql('202611070001_social_auth_profiles.sql'));
    for(const [index,id] of ids.entries()) await db.query('insert into auth.users values($1,$2,now(),$3)',[id,`member${index}@example.com`,JSON.stringify({first_name:'Fixture',last_name:'Member',preferred_language:'en'})]);
    await db.query('insert into public.admin_users values($1)',[ids[0]]);
    await login(ids[0]);
    const merged={id:'PSA-023-001',reference:'Psalm 23:1'};
    for(const l of ['en','my','zom'])Object.assign(merged,{[l+'_text']:'Approved fixture',[l+'_highlight']:'fixture',[l+'_source']:'Test only'});
    await db.query('select public.admin_import_verses($1)',[JSON.stringify([merged])]);
    await db.query('select public.admin_set_active($1,true)',[merged.id]);
    const legacy=(await db.query('select public.assign_verse_2027() as a')).rows[0].a;
    await db.exec('reset role');
    await db.exec(await sql('202612120001_chosen_language_assignment.sql'));
    await db.exec(await sql('202612120002_independent_language_catalogs.sql'));
    await db.exec(await sql('202612120003_editorial_emphasis_titles.sql'));
    assert.equal((await db.query('select active from public.bible_verses where id=$1',[merged.id])).rows[0].active,false);
    await login(ids[0]);
    await assert.rejects(db.query('select public.admin_set_active($1,true)',[merged.id]),/retired/);
    const existing=(await db.query("select public.assign_verse_2027('zm') as a")).rows[0].a;
    assert.equal(existing.id,legacy.id);assert.deepEqual(existing.translations_snapshot,legacy.translations_snapshot);
    const catalogs={};
    for(const [language,count] of [['en',157],['mm',162],['zm',144]]){
      const records=JSON.parse(await readFile(new URL('../data/catalog-'+language+'.json',import.meta.url),'utf8'));
      catalogs[language]=records;assert.equal(records.length,count);
      const imported=(await db.query('select public.admin_import_verses($1) as n',[JSON.stringify(records)])).rows[0].n;
      assert.equal(imported,count);
      await db.exec('reset role');
      const actual=(await db.query('select v.id,v.reference,v.catalog_language,t.full_text,t.reference as localized_reference from public.bible_verses v join public.verse_translations t on t.verse_id=v.id where v.catalog_language=$1',[language])).rows;
      assert.equal(actual.length,count,'Each record has only its own language translation');
      for(const row of actual){const source=records.find(r=>r.id===row.id);assert.equal(row.full_text,source.text);assert.equal(row.reference,source.reference);assert.equal(row.localized_reference,source.reference);}
      await login(ids[0]);
    }
    assert.equal((await db.query('select public.admin_catalog() as c')).rows[0].c.filter(r=>r.language).length,463);
    // English and Zomi both have Job 8:7; equal reference strings are legal in different pools.
    await db.exec('reset role');
    assert.equal((await db.query("select count(*)::int as n from public.bible_verses where reference='Job 8:7' and catalog_language is not null")).rows[0].n,2);
    await login(ids[0]);
    await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([{...catalogs.en[0],id:'EN-BAD',text:''}])]),/Missing approved text/);
    await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([{...catalogs.en[0],id:'EN-BAD',highlight:'x'.repeat(201)}])]),/Emphasis title/);
    await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify([{...catalogs.en[0],id:'EN-OTHER'}])]),/Duplicate reference/);
    await db.query('select public.admin_import_verses($1)',[JSON.stringify([{...catalogs.en[0],highlight:'Hope for your journey'}])]);
    const editorial=(await db.query('select public.admin_catalog() as c')).rows[0].c.find(row=>row.id===catalogs.en[0].id);
    assert.equal(editorial.translations.en.highlighted_phrase,'Hope for your journey');
    // Confirm that different excerpt scopes remain genuinely different records.
    const picks={en:'EN-DEU-008-008-009',mm:'MM-DEU-008-009',zm:'ZM-DEU-008-009'};
    const drawn={};
    for(const [index,language] of ['en','mm','zm'].entries()){
      await login(ids[0]);await db.query('select public.admin_set_active($1,true)',[picks[language]]);
      await login(ids[index+1]);
      drawn[language]=(await db.query('select public.assign_verse_2027($1) as a',[language])).rows[0].a;
      const expected=catalogs[language].find(r=>r.id===picks[language]);
      assert.equal(drawn[language].verse_id,picks[language]);assert.equal(drawn[language].language_code,language);
      assert.equal(drawn[language].reference_snapshot,expected.reference);
      assert.equal(drawn[language].translations_snapshot[language].full_text,expected.text);
      assert.deepEqual((await db.query('select public.assign_verse_2027($1) as a',[language==='en'?'mm':'en'])).rows[0].a,drawn[language]);
      await assert.rejects(db.query('select public.admin_import_verses($1)',[JSON.stringify(catalogs[language])]),/Administrator/);
    }
    await login(ids[0]);
    await db.query('select public.admin_import_verses($1)',[JSON.stringify([{...catalogs.en.find(r=>r.id===picks.en),text:'Updated approved fixture',highlight:'approved'}])]);
    await login(ids[1]);assert.deepEqual((await db.query("select public.assign_verse_2027('en') as a")).rows[0].a,drawn.en);
    // Deactivated English does not fall back to active Myanmar/Zomi verses.
    await login(ids[4]);await assert.rejects(db.query("select public.assign_verse_2027('en')"),/chosen language/);
    await db.exec('reset role');
    await db.exec(await sql('202612120002_independent_language_catalogs.sql'));
    await db.exec(await sql('202612120003_editorial_emphasis_titles.sql'));
    assert.equal((await db.query('select active from public.bible_verses where id=$1',[picks.mm])).rows[0].active,true,'Migration retry leaves reviewed independent pools active');
    const review=JSON.parse(await readFile(new URL('../data/catalog-review.json',import.meta.url),'utf8'));
    assert.equal(review.missing_text.filter(r=>r.language==='zm').length,15);
    assert(Object.values(catalogs).flat().every(r=>!r.text.includes('Not supplied in the source files.')));
  } finally {await db.close();}
});
