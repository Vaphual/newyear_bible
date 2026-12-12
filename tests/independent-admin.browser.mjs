// Start Vite on port 5175. Administrator API calls are mocked; catalog files are real.
import {chromium} from '@playwright/test';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
const cwd=new URL('..',import.meta.url).pathname.replace(/\/$/,'');
const env=await readFile(cwd+'/.env','utf8');
const host=new URL(env.match(/^VITE_SUPABASE_URL\s*=\s*["']?([^\s"']+)/m)[1]).hostname;
const records=JSON.parse(await readFile(cwd+'/tests/fixtures/language-verses.json','utf8'));
const sources=await Promise.all(['en','mm','zm'].map(async language=>JSON.parse(await readFile(cwd+'/data/catalog-'+language+'.json','utf8'))));
const catalog=sources.map(records=>{const r=records[0];const stored=r.language==='mm'?'my':r.language==='zm'?'zom':'en';return {id:r.id,reference:r.reference,language:r.language,active:false,assigned_count:0,translations:{[stored]:{full_text:r.text,highlighted_phrase:r.highlight,reference:r.reference,translation_source:r.source}}}});
catalog.push({id:'LEGACY-ROW',reference:'Legacy merged entry',language:null,active:false,assigned_count:1,translations:catalog[0].translations});
let imports=0;

const assignment={id:'test-assignment',verse_id:records[0].id,reference_snapshot:records[0].reference,year:2027,language_code:'en',translations_snapshot:catalog[0].translations};
const browser=await chromium.launch({executablePath:process.env.CHROME_PATH || (process.platform==='darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : undefined),headless:true});
try{
 const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(({key})=>localStorage.setItem(key,JSON.stringify({access_token:'test-access-token',refresh_token:'test-refresh-token',expires_at:Math.floor(Date.now()/1000)+3600,token_type:'bearer',user:{id:'22222222-2222-4222-8222-222222222222',email:'admin@example.com',aud:'authenticated',role:'authenticated',user_metadata:{}}})),{key:`sb-${host.split('.')[0]}-auth-token`});
 await page.route(`https://${host}/**`,async route=>{
  const url=route.request().url();let value={};
  if(url.includes('/auth/v1/user'))value={id:'22222222-2222-4222-8222-222222222222',email:'admin@example.com'};
  else if(url.includes('/profiles'))value={first_name:'Admin',last_name:'Test',preferred_language:'en'};
  else if(url.includes('/rest/v1/verse_assignments'))value=assignment;
  else if(url.includes('/rpc/assign_verse_2027'))value=assignment;
  else if(url.includes('/rpc/is_admin'))value=true;
  else if(url.includes('/rpc/admin_stats'))value={total_verses:142};
  else if(url.includes('/rpc/admin_catalog'))value=catalog;
  else if(url.includes('/rpc/admin_import_verses')){const rows=route.request().postDataJSON().records;assert(rows.every(r=>['en','mm','zm'].includes(r.language)&&r.text&&r.highlight&&r.source));imports++;value=rows.length;}
  await route.fulfill({json:value});
 });



 for(const viewport of [{width:1440,height:1000},{width:390,height:844}]){
  await page.setViewportSize(viewport);await page.goto('http://127.0.0.1:5175/admin');
  await page.getByRole('heading',{name:'Verse catalog'}).waitFor();
  await page.getByRole('button',{name:'Preview',exact:true}).first().waitFor();
  assert.equal(await page.getByRole('button',{name:'Preview',exact:true}).count(),4);
  assert(await page.getByRole('button',{name:'Retired',exact:true}).isDisabled());
  for(const [index,language] of ['en','mm','zm'].entries()){
   await page.getByRole('button',{name:'Preview',exact:true}).nth(index).click();
   const dialog=page.getByRole('dialog');await dialog.waitFor();
   assert.equal(await dialog.locator('.language-tabs button').count(),1);
   assert.equal(await dialog.locator('.scripture').textContent(),'“'+sources[index][0].text+'”');
   assert.equal(await dialog.locator('.verse-card').getAttribute('lang'),language==='mm'?'my':language==='zm'?'zom':'en');
   await dialog.getByRole('button',{name:'Close preview'}).click();
  }
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
 }
 for(const language of ['en','mm','zm']){
  await page.locator('input[type="file"]').setInputFiles(cwd+'/data/catalog-'+language+'.json');
  await page.getByRole('status').filter({hasText:'Imported '+sources[['en','mm','zm'].indexOf(language)].length+' verses.'}).waitFor();
 }

 for(const [index,language] of ['en','mm','zm'].entries()){
  const row=sources[index][0];
  const params=new URLSearchParams({language,text:row.text,highlight:row.highlight,reference:row.reference,source:row.source});
  await page.goto('http://127.0.0.1:5175/shared-verse?'+params.toString());await page.locator('.promise').waitFor();
  assert.equal(await page.locator('.promise').textContent(),row.highlight);
  assert.equal(await page.locator('.scripture').textContent(),'“'+row.text+'”');
 }
 assert.equal(imports,3);assert.deepEqual(errors,[]);
 console.log('PASS: independent catalog labels; isolated-language previews; retired legacy rows; all three import files; desktop/mobile.');
}finally{await browser.close()}
