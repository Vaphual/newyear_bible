// Start Vite on port 5175, then run node tests/portrait-export.browser.mjs.
import { chromium } from '@playwright/test';
import { readFile, writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
const {loadCatalogFixtures} = await import('./catalog-fixtures.mjs');
const records = await loadCatalogFixtures();
const browser = await chromium.launch({
  executablePath: process.env.CHROME_PATH || (process.platform === 'darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : undefined),
  headless: true,
});
try {
  const page = await browser.newPage({ reducedMotion: 'reduce' });
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  for (const viewport of [{ width: 1440, height: 1000 }, { width: 390, height: 844 }]) {
    await page.setViewportSize(viewport);
    await page.goto('http://127.0.0.1:5175/preview');
    await page.locator('.verse-card').waitFor();
    const result = await page.evaluate(async records => {
      const { preparePortraitCard, exportVerseCard } = await import('/src/export.ts');
      const card = document.querySelector('.verse-card');
      const minFont = { en: Infinity, zom: Infinity, my: Infinity };
      const longest = {};
      for (const record of records) {
        for (const language of ['en', 'zom', 'my']) {
          if (!record[language + '_text']) continue;
          card.classList.toggle('myanmar', language === 'my');
          card.lang = language;
          card.querySelector('.promise').textContent = record[language + '_highlight'];
          card.querySelector('.scripture').textContent = '“' + record[language + '_text'] + '”';
          card.querySelector('.reference').textContent = record[language + '_reference'] || record.reference;
          void card.offsetHeight;
          await document.fonts.ready;
          const before = card.getBoundingClientRect().toJSON();
          const portrait = await preparePortraitCard(card).catch(error => {throw Error(record.id + ' ' + language + ': ' + error.message)});
          try {
            const rect = portrait.getBoundingClientRect();
            if (rect.width !== 360 || rect.height !== 640) throw Error('Incorrect dimensions: ' + record.id);
            const inner = portrait.querySelector('.card-inner').getBoundingClientRect();
            for (const selector of ['.promise', '.scripture', '.reference', '.gold-line', '.card-bottom']) {
              const item = portrait.querySelector(selector);
              const bounds = item.getBoundingClientRect();
              if (bounds.top < inner.top || bounds.bottom > inner.bottom || bounds.left < inner.left || bounds.right > inner.right || item.scrollWidth > item.clientWidth + 1)
                throw Error(`Clipped ${record.id} ${language} ${selector}`);
            }
            if (!portrait.querySelector('.scripture').textContent.includes(record[language + '_text'])) throw Error('Lost verse text');
            const headlineBounds = portrait.querySelector('.headline-section').getBoundingClientRect();
            const verseBounds = portrait.querySelector('.scripture-section').getBoundingClientRect();
            const title = portrait.querySelector('.promise').getBoundingClientRect();
            const verse = portrait.querySelector('.scripture').getBoundingClientRect();
            if (verseBounds.top - headlineBounds.bottom < 11.9 || title.bottom > headlineBounds.bottom - 5 || verse.top < verseBounds.top + 5 || verse.bottom > verseBounds.bottom - 5) throw Error(`Overlapping or clipped text ${record.id} ${language}`);
            minFont[language] = Math.min(minFont[language], parseFloat(getComputedStyle(portrait.querySelector('.scripture')).fontSize));
          } finally { portrait.remove(); }
          if (JSON.stringify(before) !== JSON.stringify(card.getBoundingClientRect().toJSON())) throw Error('Changed onscreen card');
          if (!longest[language] || record[language + '_text'].length > longest[language][language + '_text'].length) longest[language] = record;
        }
      }
      const images = [];
      longest['zom-example'] = records.find(record => record.id === 'ZM-GEN-028-014B');
      for (const sample of ['en', 'zom', 'my', 'zom-example']) {
        const language = sample === 'zom-example' ? 'zom' : sample;
        const record = longest[sample];
        card.classList.toggle('myanmar', language === 'my');
        card.lang = language;
        card.querySelector('.promise').textContent = record[language + '_highlight'];
        card.querySelector('.scripture').textContent = '“' + record[language + '_text'] + '”';
        card.querySelector('.reference').textContent = record[language + '_reference'] || record.reference;
        const file = await exportVerseCard(card, 'portrait.png');
        const bitmap = await createImageBitmap(file);
        if (bitmap.width !== 1080 || bitmap.height !== 1920) throw Error('Incorrect PNG ratio');
        const canvas = document.createElement('canvas');
        canvas.width = bitmap.width; canvas.height = bitmap.height;
        const context = canvas.getContext('2d');
        context.drawImage(bitmap, 0, 0);
        const pixels = context.getImageData(0, 0, canvas.width, canvas.height).data;
        const leaf = context.getImageData(Math.round(canvas.width * .93), Math.round(canvas.height * .08), 1, 1).data;
        const wash = context.getImageData(Math.round(canvas.width * .05), Math.round(canvas.height * .91), 1, 1).data;
        if (leaf[1] <= leaf[2] + 5 || wash[2] <= wash[0] + 10) throw Error('Watercolor artwork was cropped or lost during export');

        let opaque = 0; let dark = 0;
        for (let i = 0; i < pixels.length; i += 4) {
          if (pixels[i + 3] > 200) opaque++;
          if (pixels[i + 3] > 200 && pixels[i] < 100 && pixels[i + 1] < 100 && pixels[i + 2] < 100) dark++;
        }
        if (opaque < canvas.width * canvas.height * 0.9 || dark < 1000) throw Error('PNG is blank or missing text');
        bitmap.close();
        const bytes = new Uint8Array(await file.arrayBuffer());
        let binary = '';
        for (const byte of bytes) binary += String.fromCharCode(byte);
        images.push({ language: sample, id: record.id, base64: btoa(binary), size: file.size });
      }
      if (document.querySelector('.export-portrait')) throw Error('Export clone was not cleaned up');
      return { count: records.length, minFont, images };
    }, records);
    for (const item of result.images) {
      assert(item.size > 10000);
      await writeFile(`/tmp/fgaim-portrait-${viewport.width}-${item.language}.png`, Buffer.from(item.base64, 'base64'));
    }
    console.log(`PASS: ${viewport.width}px viewport, ${result.count} complete translations fit; real 1080×1920 PNGs for longest en/zom/my verses. Minimum scripture font sizes:`, result.minFont);
  }
  assert.deepEqual(errors, []);
} finally { await browser.close(); }
