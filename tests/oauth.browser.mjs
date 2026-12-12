// Run with Vite on port 5175. OAuth session responses and member data are mocked; no real account login occurs.
import {chromium} from '@playwright/test';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
const cwd=new URL('..',import.meta.url).pathname.replace(/\/$/,'');
const env=await readFile(cwd+'/.env','utf8');
const host=new URL(env.match(/^VITE_SUPABASE_URL\s*=\s*["']?([^\s"']+)/m)[1]).hostname;
const records=JSON.parse(await readFile(cwd+'/tests/fixtures/language-verses.json','utf8'));
const catalog=records.map(r=>({id:r.id,reference:r.reference,assigned_count:0,active:false,translations:Object.fromEntries(['en','zom','my'].map(l=>[l,{full_text:r[l+'_text'],highlighted_phrase:r[l+'_highlight'],reference:r[l+'_reference'],translation_source:r[l+'_source']}]))}));
const assignment={id:'test-assignment',verse_id:records[0].id,reference_snapshot:records[0].reference,year:2027,language_code:'en',translations_snapshot:catalog[0].translations};
const browser=await chromium.launch({executablePath:process.env.CHROME_PATH || (process.platform==='darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : undefined),headless:true});
try{
 const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(({key})=>{
  if(location.hash || location.search) return;
  localStorage.setItem(key,JSON.stringify({access_token:'test-access-token',refresh_token:'test-refresh-token',expires_at:Math.floor(Date.now()/1000)+3600,token_type:'bearer',user:{id:'22222222-2222-4222-8222-222222222222',email:'admin@example.com',aud:'authenticated',role:'authenticated',user_metadata:{}}}));
 },{key:`sb-${host.split('.')[0]}-auth-token`});
 await page.route(`https://${host}/**`,async route=>{
  const url=route.request().url();let value={};
  if(url.includes('/auth/v1/user'))value={id:'22222222-2222-4222-8222-222222222222',email:'admin@example.com'};
  else if(url.includes('/profiles'))value={first_name:'Admin',last_name:'Test',preferred_language:'en'};
  else if(url.includes('/rest/v1/verse_assignments'))value=assignment;
  else if(url.includes('/rpc/assign_verse_2027'))value=assignment;
  else if(url.includes('/rpc/is_admin'))value=true;
  else if(url.includes('/rpc/admin_stats'))value={total_verses:142};
  else if(url.includes('/rpc/admin_catalog'))value=catalog;
  await route.fulfill({json:value});
 });



 const base=process.env.APP_URL || 'http://127.0.0.1:5175';
 await page.route(`https://${host}/rest/v1/profiles**`,()=>{});
 await page.goto(base+'/login');
 if(process.env.EXPECT_BLOCKED){
  await page.getByText('Preparing your space…',{exact:true}).waitFor();
  await page.waitForTimeout(2000);
  assert.equal(await page.locator('.scripture').count(),0);
  console.log('CONFIRMED: deployed session startup stays on Preparing your space while profile request stalls.');
 }else{
  await page.waitForURL('**/my-verse');await page.locator('.scripture').waitFor({timeout:5000});
  console.log('PASS: saved session loads verse while profile request is stalled.');
  await page.evaluate(()=>{localStorage.clear();sessionStorage.clear()});
  await page.setViewportSize({width:390,height:844});
  const tokenPart=value=>Buffer.from(JSON.stringify(value)).toString('base64url');
  const accessToken=tokenPart({alg:'HS256',typ:'JWT'})+'.'+tokenPart({sub:'22222222-2222-4222-8222-222222222222',aud:'authenticated',exp:Math.floor(Date.now()/1000)+3600})+'.fake-test-signature';
  const params=new URLSearchParams({access_token:accessToken,refresh_token:'fake-test-refresh',expires_in:'3600',expires_at:String(Math.floor(Date.now()/1000)+3600),token_type:'bearer',type:'oauth'});
  await page.goto(base+'/login#'+params.toString());
  await page.waitForURL('**/my-verse');await page.locator('.scripture').waitFor({timeout:5000});
  console.log('PASS: simulated OAuth callback processes URL session and reaches verse with stalled profile.');
  await page.evaluate(()=>{localStorage.clear();sessionStorage.clear()});
  await page.goto(base+'/login?error=access_denied&error_description=Sign-in%20canceled');
  await page.getByText('Sign-in canceled',{exact:true}).waitFor();
  console.log('PASS: canceled callback returns a visible login error.');
 }
 assert.deepEqual(errors,[]);

}finally{await browser.close()}
