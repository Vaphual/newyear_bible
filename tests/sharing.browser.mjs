// Run against the local Vite server on port 5175. All account and native sharing calls are mocked.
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
  await route.fulfill({json:value});
 });


 await page.route('**/src/export.ts*',route=>route.fulfill({contentType:'application/javascript',body:`export const cardFormats={story:{label:'Story',ratio:'9:16',outputWidth:1080,outputHeight:1920},feed:{label:'Portrait feed',ratio:'4:5',outputWidth:1080,outputHeight:1350},square:{label:'Square',ratio:'1:1',outputWidth:1080,outputHeight:1080}};export async function exportVerseCard(element, filename) { await new Promise(r=>setTimeout(r,400)); if(window.failExport){throw Error('Image rendering failed')} return new File([element.textContent],filename,{type:'image/png'}); }`}));

 for(const viewport of [{width:1440,height:1000},{width:390,height:844}]){
  await page.setViewportSize(viewport);await page.goto('http://127.0.0.1:5175/my-verse');
  const share=page.getByRole('button',{name:'Share',exact:true});await share.waitFor();
  assert.deepEqual(await page.locator('.card-actions button').evaluateAll(items=>items.map(b=>b.getAttribute('aria-label')||b.textContent.trim())),['Share','Download','Print verse card']);
  assert.equal(await page.getByRole('button',{name:'Facebook',exact:true}).count(),0);
  assert.equal(await page.getByRole('button',{name:'Instagram',exact:true}).count(),0);
  assert.equal(await page.locator('.verse-share-dialog').count(),0);
  await page.evaluate(()=>{
   window.shared=[];
   Object.defineProperty(navigator,'canShare',{configurable:true,value:()=>true});
   Object.defineProperty(navigator,'share',{configurable:true,value:async data=>{window.shared.push(data.files[0].name)}});
  });
  await share.click();
  const dialog=page.getByRole('dialog',{name:'Share your verse'});
  await dialog.waitFor();
  for(const format of ['story','feed','square']){
   await dialog.locator(`input[value="${format}"]`).check();
   const send=dialog.getByRole('button',{name:'Share image',exact:true});await send.waitFor();
   assert(await dialog.evaluate(element=>{
    const rect=element.getBoundingClientRect();
    return Math.abs(rect.left+rect.width/2-innerWidth/2)<2 && Math.abs(rect.top+rect.height/2-innerHeight/2)<2 && rect.top>=0 && rect.bottom<=innerHeight;
   }),'Share popup must be centered within the viewport');
   await send.click();
   await dialog.getByRole('status').filter({hasText:'Your card is ready to share.'}).waitFor();
   assert.match(await page.evaluate(()=>window.shared.at(-1)),new RegExp('-en-'+format+'\\.png$'));
  }
  const formattedDownload=page.waitForEvent('download');await dialog.getByRole('button',{name:'Download image'}).click();assert.match((await formattedDownload).suggestedFilename(),/-square.png$/);
  await dialog.getByRole('button',{name:'Close sharing'}).click();
  await page.evaluate(()=>{
   Object.defineProperty(navigator,'canShare',{configurable:true,value:()=>false});
   Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async text=>{window.copied=text}}});
  });
  await share.click();await dialog.getByRole('button',{name:'Copy verse & link'}).click();await dialog.getByRole('status').filter({hasText:'Verse and website link copied.'}).waitFor();
  assert((await page.evaluate(()=>window.copied)).includes(records[0].en_text));
  await dialog.getByRole('button',{name:'Close sharing'}).click();
  const download=page.waitForEvent('download');await page.getByRole('button',{name:'Download',exact:true}).click();assert.match((await download).suggestedFilename(),/-en.png$/);
  await page.evaluate(()=>{window.printed=false;window.print=()=>{window.printed=true}});
  await page.getByRole('button',{name:'Print verse card'}).click();assert(await page.evaluate(()=>window.printed));
  await page.evaluate(()=>{
   Object.defineProperty(navigator,'canShare',{configurable:true,value:()=>true});
   Object.defineProperty(navigator,'share',{configurable:true,value:async()=>{throw new DOMException('cancel','AbortError')}});
  });
  await share.click();await dialog.getByRole('button',{name:'Share image',exact:true}).click();
  await page.waitForFunction(()=>!document.querySelector('.share-dialog-actions button').disabled);
  assert.equal(await dialog.getByRole('status').count(),0);
  await page.keyboard.press('Escape');await dialog.waitFor({state:'detached'});
  await page.evaluate(()=>{window.failExport=true});
  await share.click();await dialog.getByRole('alert').filter({hasText:'Image rendering failed'}).waitFor();
  await page.evaluate(()=>{window.failExport=false});
  await dialog.getByRole('button',{name:'Try again'}).click();
  await dialog.getByRole('button',{name:'Share image',exact:true}).waitFor();
  await dialog.getByRole('button',{name:'Close sharing'}).click();
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
 }
 assert.deepEqual(errors,[]);console.log('PASS: Share/Download/Print controls; three format choices and filenames; export retry; native image sharing; clipboard fallback; PNG download; print; cancellation; desktop/mobile.');

}finally{await browser.close()}
