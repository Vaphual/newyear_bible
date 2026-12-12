// Start Vite on port 5175. Uses the approved catalogs and real PNG rendering.
import { chromium } from '@playwright/test';
import assert from 'node:assert/strict';
import { loadCatalogFixtures } from './catalog-fixtures.mjs';
const records = await loadCatalogFixtures();
const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH || (process.platform === 'darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : undefined), headless: true });
try {
 const page=await browser.newPage();
 await page.setViewportSize({width:390,height:844});
 await page.goto('http://127.0.0.1:5175/preview');await page.locator('.verse-card').waitFor();
 const result=await page.evaluate(async records=>{
  const {cardFormats,preparePortraitCard,exportVerseCard}=await import('/src/export.ts');
  const card=document.querySelector('.verse-card');
  const longest={};let checked=0;let images=0;
  function setVerse(record,language){
   card.classList.toggle('myanmar',language==='my');card.lang=language;
   card.querySelector('.promise').textContent=record[language+'_highlight'];
   card.querySelector('.scripture').textContent='“'+record[language+'_text']+'”';
   card.querySelector('.reference').textContent=record[language+'_reference']||record.reference;
  }
  for(const record of records)for(const language of ['en','my','zom']){
   if(!record[language+'_text'])continue;
   setVerse(record,language);
   if(!longest[language]||record[language+'_text'].length>longest[language][language+'_text'].length)longest[language]=record;
   for(const [format,size]of Object.entries(cardFormats)){
    const clone=await preparePortraitCard(card,format);
    try{
     const rect=clone.getBoundingClientRect();
     if(rect.width!==size.width||rect.height!==size.height)throw Error('Wrong size '+format);
     const inner=clone.querySelector('.card-inner').getBoundingClientRect();
     for(const selector of ['.promise','.scripture','.reference','.card-bottom']){
      const element=clone.querySelector(selector),bounds=element.getBoundingClientRect();
      if(bounds.left<inner.left-1||bounds.right>inner.right+1||bounds.top<inner.top-1||bounds.bottom>inner.bottom+1||element.scrollWidth>element.clientWidth+1)throw Error('Clipped '+record.id+' '+format+' '+selector);
     }
     const title=clone.querySelector('.headline-section').getBoundingClientRect(),verse=clone.querySelector('.scripture-section').getBoundingClientRect();
     if(title.bottom>=verse.top)throw Error('Overlapping '+record.id+' '+format);
     checked++;
    }finally{clone.remove()}
   }
  }
  for(const [language,record]of Object.entries(longest))for(const [format,size]of Object.entries(cardFormats)){
   setVerse(record,language);
   const file=await exportVerseCard(card,'test.png',format),bitmap=await createImageBitmap(file);
   if(bitmap.width!==size.outputWidth||bitmap.height!==size.outputHeight)throw Error('Incorrect PNG '+format+' '+bitmap.width+'x'+bitmap.height);
   const canvas=document.createElement('canvas');canvas.width=bitmap.width;canvas.height=bitmap.height;
   const ctx=canvas.getContext('2d');ctx.drawImage(bitmap,0,0);
   const data=ctx.getImageData(0,0,canvas.width,canvas.height).data;let opaque=0,dark=0;
   for(let i=0;i<data.length;i+=4){if(data[i+3]>250)opaque++;if(data[i]<90&&data[i+1]<110&&data[i+2]<120)dark++}
   if(opaque<canvas.width*canvas.height*.99||dark<1000)throw Error('Blank or transparent PNG '+format);
   bitmap.close();images++;
  }
  return {checked,images,leftover:document.querySelectorAll('.export-portrait').length};
 },records);
 assert.equal(result.checked,463*3);assert.equal(result.images,9);assert.equal(result.leftover,0);
 console.log('PASS: all 463 verses fit Story, Feed, and Square; nine real PNGs have expected dimensions and visible content.');
}finally{await browser.close()}
