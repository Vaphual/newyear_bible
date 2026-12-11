// Run against the local Vite server on port 5175. All account and native sharing calls are mocked.
import {chromium} from '@playwright/test';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
const cwd=new URL('..',import.meta.url).pathname.replace(/\/$/,'');
const env=await readFile(cwd+'/.env','utf8');
const host=new URL(env.match(/^VITE_SUPABASE_URL\s*=\s*["']?([^\s"']+)/m)[1]).hostname;
const records=JSON.parse(await readFile(cwd+'/data/verses-import.json','utf8'));
const catalog=records.map(r=>({id:r.id,reference:r.reference,assigned_count:0,active:false,translations:Object.fromEntries(['en','zom','my'].map(l=>[l,{full_text:r[l+'_text'],highlighted_phrase:r[l+'_highlight'],reference:r[l+'_reference'],translation_source:r[l+'_source']}]))}));
const assignment={id:'test-assignment',verse_id:records[0].id,reference_snapshot:records[0].reference,year:2027,translations_snapshot:catalog[0].translations};
const browser=await chromium.launch({executablePath:process.env.CHROME_PATH || (process.platform==='darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : undefined),headless:true});
try{
 const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(({key})=>localStorage.setItem(key,JSON.stringify({access_token:'test-access-token',refresh_token:'test-refresh-token',expires_at:Math.floor(Date.now()/1000)+3600,token_type:'bearer',user:{id:'22222222-2222-4222-8222-222222222222',email:'admin@example.com',aud:'authenticated',role:'authenticated',user_metadata:{}}})),{key:`sb-${host.split('.')[0]}-auth-token`});
 await page.route(`https://${host}/**`,async route=>{
  const url=route.request().url();let value={};
  if(url.includes('/auth/v1/user'))value={id:'22222222-2222-4222-8222-222222222222',email:'admin@example.com'};
  else if(url.includes('/profiles'))value={first_name:'Admin',last_name:'Test',preferred_language:'en'};
  else if(url.includes('/rpc/assign_verse_2027'))value=assignment;
  else if(url.includes('/rpc/is_admin'))value=true;
  else if(url.includes('/rpc/admin_stats'))value={total_verses:142};
  else if(url.includes('/rpc/admin_catalog'))value=catalog;
  await route.fulfill({json:value});
 });


 await page.route('**/src/export.ts',route=>route.fulfill({contentType:'application/javascript',body:`export async function exportVerseCard(element, filename) { await new Promise(r=>setTimeout(r,400)); if(window.failExport){window.failExport=false;throw Error('Image rendering failed')} return new File([element.textContent],filename,{type:'image/png'}); }`}));
 for(const viewport of [{width:1440,height:1000},{width:390,height:844}]){
  await page.setViewportSize(viewport);await page.goto('http://127.0.0.1:5175/my-verse');
  const facebook=page.getByRole('button',{name:'Facebook',exact:true});await facebook.waitFor();
  await page.evaluate(()=>{
   Object.defineProperty(navigator,'userAgent',{configurable:true,value:'Mozilla/5.0 (Macintosh; Intel Mac OS X) Chrome/140.0'});
   Object.defineProperty(navigator,'maxTouchPoints',{configurable:true,value:0});
   Object.defineProperty(navigator,'canShare',{configurable:true,value:()=>true});
   Object.defineProperty(navigator,'share',{configurable:true,value:async()=>{throw Error('Mac flow must not invoke native sharing')}});
   window.opened=[];window.open=url=>{window.opened.push(url);return null};
  });
  await facebook.click();const macDialog=page.getByRole('dialog',{name:'Share on Facebook'});
  await macDialog.getByRole('button',{name:'Download image and open Facebook'}).waitFor();
  assert.equal(await macDialog.getByRole('button',{name:'Share verse image'}).count(),0);
  const macDownload=page.waitForEvent('download');await macDialog.getByRole('button',{name:'Download image and open Facebook'}).click();
  assert.match((await macDownload).suggestedFilename(),/-en.png$/);assert.equal(await page.evaluate(()=>window.opened[0]),'https://www.facebook.com/');
  await page.keyboard.press('Escape');
  await page.evaluate(()=>{
   Object.defineProperty(navigator,'userAgent',{configurable:true,value:'Test native-sharing browser'});
   Object.defineProperty(navigator,'canShare',{configurable:true,value:()=>false});
  });
  await facebook.click();const dialog=page.getByRole('dialog',{name:'Share on Facebook'});
  await dialog.waitFor({state:'visible'});await dialog.getByText('Preparing your verse image…').waitFor();
  await dialog.getByText('Download your verse image and open Facebook.',{exact:false}).waitFor();
  const download=page.waitForEvent('download');await dialog.getByRole('button',{name:'Download image',exact:true}).click();assert.match((await download).suggestedFilename(),/-en.png$/);
  assert.equal(await dialog.getByRole('link',{name:'Open Facebook'}).getAttribute('href'),'https://www.facebook.com/');
  await page.keyboard.press('Escape');assert(await facebook.evaluate(el=>document.activeElement===el));
  await page.evaluate(()=>{
   window.mode='cancel';window.shared=[];
   document.addEventListener('click',()=>{window.freshClick=true;setTimeout(()=>window.freshClick=false,0)},true);
   Object.defineProperty(navigator,'canShare',{configurable:true,value:()=>true});
   Object.defineProperty(navigator,'share',{configurable:true,value:async data=>{
    if(!window.freshClick)throw new Error('Sharing lost click activation');
    if(window.mode==='cancel')throw new DOMException('cancel','AbortError');
    if(window.mode==='denied')throw new DOMException('denied','NotAllowedError');
    window.shared.push(data.files[0].name);
   }});
  });
  await facebook.click();await dialog.getByRole('button',{name:'Share verse image'}).click();
  await dialog.getByText('Sharing was canceled or no app was available.',{exact:false}).waitFor();
  assert.equal(await dialog.getByRole('button',{name:'Share verse image'}).count(),0);
  await page.keyboard.press('Escape');await facebook.click();
  await page.evaluate(()=>window.mode='denied');await dialog.getByRole('button',{name:'Share verse image'}).click();
  await dialog.getByText('The browser could not open image sharing.',{exact:false}).waitFor();
  await page.keyboard.press('Escape');await facebook.click();
  await page.evaluate(()=>window.mode='success');await dialog.getByRole('button',{name:'Share verse image'}).click();
  await dialog.waitFor({state:'hidden'});assert.equal(await page.evaluate(()=>window.shared.length),1);
  await page.evaluate(()=>window.failExport=true);
  await page.getByRole('button',{name:'Instagram',exact:true}).click();const instagram=page.getByRole('dialog',{name:'Share on Instagram'});
  await instagram.getByText('Image rendering failed',{exact:false}).waitFor();await instagram.getByRole('button',{name:'Try preparing again'}).click();
  await instagram.getByRole('button',{name:'Share verse image'}).click();await instagram.waitFor({state:'hidden'});
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
 }
 assert.deepEqual(errors,[]);console.log('PASS: Mac Chrome download-and-open flow; immediate dialog and progress; unsupported native sharing; PNG download; app links; native share click activation; visible cancel/denial feedback; export failure/retry; desktop/mobile.');

}finally{await browser.close()}
