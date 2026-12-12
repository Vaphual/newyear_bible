// Start Vite on port 5175. Account and assignment API responses are mocked.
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
 const page=await browser.newPage({reducedMotion:'reduce'});const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(({key})=>localStorage.setItem(key,JSON.stringify({access_token:'test-access-token',refresh_token:'test-refresh-token',expires_at:Math.floor(Date.now()/1000)+3600,token_type:'bearer',user:{id:'22222222-2222-4222-8222-222222222222',email:'admin@example.com',aud:'authenticated',role:'authenticated',user_metadata:{}}})),{key:`sb-${host.split('.')[0]}-auth-token`});

 let existing = null;
 let draws = 0;
 let failNextDraw = false;
 await page.route(`https://${host}/**`, async route => {
  const url = route.request().url();
  if (url.includes('/rest/v1/verse_assignments')) return route.fulfill({json:existing});
  if (url.includes('/rpc/assign_verse_2027')) {
   draws++;
   if (failNextDraw) { failNextDraw=false; return route.fulfill({status:503,json:{message:'Temporary test failure'}}); }
   const language=route.request().postDataJSON().chosen_language;
   assert(['en','mm','zm'].includes(language));
   const stored=language==='mm'?'my':language==='zm'?'zom':'en';
   existing ||= {...assignment,language_code:language,translations_snapshot:{[language]:catalog[0].translations[stored]}};
   return route.fulfill({json:existing});
  }
  if (url.includes('/profiles')) return route.fulfill({json:{first_name:'Member',last_name:'Test',preferred_language:'my'}});
  if (url.includes('/auth/v1/user')) return route.fulfill({json:{id:'22222222-2222-4222-8222-222222222222',email:'member@example.com'}});
  return route.fulfill({json:{}});
 });
 for (const viewport of [{width:1440,height:1000},{width:390,height:844}]) {
  await page.setViewportSize(viewport);
  for (const language of ['en','mm','zm']) {
   existing=null;draws=0;
   await page.goto('http://127.0.0.1:5175/my-verse');
   await page.getByRole('heading',{name:'Choose your verse language'}).waitFor();
   assert.deepEqual(await page.locator('input[name="verse-language"]').evaluateAll(inputs=>inputs.map(input=>input.value)),['en','mm','zm']);
   assert.equal(await page.locator('input[name="verse-language"]:checked').count(),0,'A saved preference must not preselect or draw');
   assert(await page.locator('.language-choice label').evaluateAll(labels=>labels.every(label=>{
    const row=label.getBoundingClientRect();const input=label.querySelector('input').getBoundingClientRect();const text=label.querySelector('span').getBoundingClientRect();
    return input.width<=20 && input.width>=16 && text.left>=input.right+10 && text.right<=row.right-12 && text.top>=row.top && text.bottom<=row.bottom;
   })),'Radio and text must remain together inside each row');

   const draw=page.getByRole('button',{name:'Draw my verse'});
   assert(await draw.isDisabled());assert.equal(draws,0);
   await page.locator(`input[name="verse-language"][value="${language}"]`).check();
   assert.equal(draws,0,'Selecting a language must not draw yet');
   if(language==='en')await page.screenshot({path:`/tmp/fgaim-language-choice-${viewport.width}.png`,fullPage:true});
   await page.locator('.language-choice').evaluate(form=>{
    form.dispatchEvent(new Event('submit',{bubbles:true,cancelable:true}));
    form.dispatchEvent(new Event('submit',{bubbles:true,cancelable:true}));
   });
   await page.locator('.scripture').waitFor();
   const stored=language==='mm'?'my':language==='zm'?'zom':'en';
   const text='“'+records[0][stored+'_text']+'”';
   assert.equal(await page.locator('.scripture').textContent(),text);
   assert.equal(await page.locator('.promise').textContent(),records[0][stored+'_highlight']);
   assert.equal(await page.locator('.verse-card').getAttribute('lang'),stored);
   assert.equal(draws,1,'Double submission may only send one draw');
   const homeLink=page.getByRole('link',{name:'Home',exact:true});
   if(!await homeLink.isVisible())await page.getByRole('button',{name:'Open menu'}).click();
   await homeLink.click();
   await page.getByRole('region',{name:'Your 2027 verse'}).waitFor();
   assert.equal(await page.locator('.home-assigned-verse .scripture').textContent(),text);
   assert.match(await page.locator('.hero h1').innerText(),/New Year\s+Bible Verse 2027/);
   assert.equal(await page.getByRole('link',{name:'Get My Verse',exact:true}).count(),0);
   assert.equal(draws,1,'Home may only read the assigned verse');
   await page.evaluate(()=>document.fonts.ready);
   assert(await page.evaluate(()=>{
    const note=document.querySelector('.home-assigned-verse>p').getBoundingClientRect();
    const caption=document.querySelector('.hero-caption').getBoundingClientRect();
    return note.bottom<=caption.top;
   }),'Assigned-verse label must not overlap the homepage caption');

   await page.screenshot({path:`/tmp/fgaim-home-${viewport.width}-${language}.png`,fullPage:true});
   assert.equal(await page.getByRole('link',{name:'Open My Verse',exact:true}).count(),0);
   await page.evaluate(()=>{
    window.sharedFile=null;
    Object.defineProperty(navigator,'canShare',{configurable:true,value:()=>true});
    Object.defineProperty(navigator,'share',{configurable:true,value:async data=>{window.sharedFile=data.files[0].name}});
   });
   await page.locator('.hero').getByRole('button',{name:'Share',exact:true}).click();
   const dialog=page.getByRole('dialog',{name:'Share your verse'});
   await dialog.getByRole('button',{name:'Share image',exact:true}).click();
   await dialog.getByRole('status').filter({hasText:'Your card is ready to share.'}).waitFor();
   assert.equal(await page.evaluate(()=>window.sharedFile),`FGAIM-2027-${assignment.verse_id}-${language}-story.png`);
   assert.equal(new URL(page.url()).pathname,'/','Sharing stays on the homepage');
   assert.equal(draws,1,'Sharing must not redraw');
   await dialog.getByRole('button',{name:'Close sharing'}).click();
   await page.goto('http://127.0.0.1:5175/my-verse');await page.locator('.scripture').waitFor();

   assert.equal(await page.locator('.language-tabs').count(),0);
   assert.equal(await page.getByRole('combobox',{name:'Preferred Bible language'}).count(),0);
   await page.reload();await page.locator('.scripture').waitFor();
   assert.equal(await page.locator('.scripture').textContent(),text);assert.equal(draws,1,'Refresh must read, never redraw');
   await page.goto('http://127.0.0.1:5175/login');await page.waitForURL('**/my-verse');await page.locator('.scripture').waitFor();
   assert.equal(await page.locator('.scripture').textContent(),text);assert.equal(draws,1,'Another login must retain the draw');
   assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
  }
 }
 existing=null;draws=0;failNextDraw=true;
 await page.goto('http://127.0.0.1:5175/my-verse');await page.locator('input[value="mm"]').check();
 await page.getByRole('button',{name:'Draw my verse'}).click();await page.getByRole('alert').filter({hasText:'Temporary test failure'}).waitFor();
 await page.getByRole('button',{name:'Draw my verse'}).click();await page.locator('.scripture').waitFor();assert.equal(draws,2);assert.equal(existing.language_code,'mm');
 // Legacy snapshots retain my/zom keys even though the selected language uses mm/zm.
 existing={...assignment,language_code:'mm',translations_snapshot:catalog[0].translations};draws=0;
 await page.goto('http://127.0.0.1:5175/my-verse');await page.locator('.scripture').waitFor();
 assert.equal(await page.locator('.scripture').textContent(),'“'+records[0].my_text+'”');assert.equal(draws,0);
 const compatibility=await page.evaluate(async()=>{
  const {normalizeLanguage,storedLanguage}=await import('/src/lib.ts');
  return [normalizeLanguage('my'),normalizeLanguage('zom'),storedLanguage('mm'),storedLanguage('zm')];
 });
 assert.deepEqual(compatibility,['mm','zm','my','zom']);

 existing=null;draws=0;
 await page.goto('http://127.0.0.1:5175/');await page.getByRole('link',{name:'Get My Verse',exact:true}).waitFor();
 assert.equal(await page.locator('.home-assigned-verse').count(),0);assert.equal(draws,0);
 const guest=await browser.newContext({viewport:{width:390,height:844}});const guestPage=await guest.newPage();
 await guestPage.goto('http://127.0.0.1:5175/');await guestPage.locator('.hero').getByRole('link',{name:'Get My Verse',exact:true}).waitFor();
 assert.match(await guestPage.locator('.hero h1').innerText(),/New Year\s+Bible Verse 2027/);
 assert.equal(await guestPage.locator('.home-assigned-verse').count(),0);await guest.close();
 assert.deepEqual(errors,[]);
 console.log('PASS: en/mm/zm required choice; no automatic draw; one submit; correct language; no language switching; refresh/login preservation; failure retry; desktop/mobile.');
} finally {await browser.close();}
