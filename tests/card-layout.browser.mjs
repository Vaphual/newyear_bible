// Start Vite on port 5175, then run node tests/card-layout.browser.mjs.
import { chromium } from '@playwright/test';
import { readFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
const {loadCatalogFixtures} = await import('./catalog-fixtures.mjs');
const records = await loadCatalogFixtures();
const browser = await chromium.launch({executablePath: process.env.CHROME_PATH || (process.platform === 'darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : undefined), headless: true});
try {
  const page = await browser.newPage({reducedMotion: 'reduce'});
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  for (const width of [1440, 390, 320]) {
    await page.setViewportSize({width, height:1000});
    await page.goto('http://127.0.0.1:5175/preview');
    await page.locator('.verse-card').waitFor();
    const sizes = await page.evaluate(async records => {
      const { createElement } = (await import('/node_modules/.vite/deps/react.js')).default;
      const { createRoot } = (await import('/node_modules/.vite/deps/react-dom_client.js')).default;
      const { flushSync } = (await import('/node_modules/.vite/deps/react-dom.js')).default;
      const { BibleVerseCard } = await import('/src/components/VerseCard.tsx');
      const host = document.createElement('div');
      host.style.cssText = 'position:absolute;top:0;left:19px;width:calc(100% - 38px);max-width:500px';
      document.body.appendChild(host);
      const root = createRoot(host);
      const sizes = new Set();
      const fonts = new Set();
      for (const record of records) {
        for (const language of ['en','zom','my']) {
          if (!record[language+'_text']) continue;
          const assignment = {id:record.id, verse_id:record.id, year:2027, reference_snapshot:record.reference, translations_snapshot:{[language]:{full_text:record[language+'_text'],highlighted_phrase:record[language+'_highlight'],reference:record[language+'_reference'],translation_source:record[language+'_source']}}};
          flushSync(() => root.render(createElement(BibleVerseCard, {assignment, language: language === 'my' ? 'mm' : language === 'zom' ? 'zm' : language})));
          await document.fonts.ready;
          await new Promise(requestAnimationFrame);
          const card = host.querySelector('.verse-card');
          const rect = card.getBoundingClientRect();
          sizes.add(`${rect.width}:${rect.height}`);
          if (Math.abs(rect.width / rect.height - 9 / 16) > .001) throw Error('Card ratio changed');
          if (Math.abs(rect.width - Math.min(360,innerWidth-38)) > 1) throw Error('Unexpected card width');
          const inner = card.querySelector('.card-inner').getBoundingClientRect();
          for (const selector of ['.promise','.scripture','.reference','.gold-line','.card-bottom']) {
            const node = card.querySelector(selector);
            const bounds = node.getBoundingClientRect();
            if (bounds.top < inner.top || bounds.bottom > inner.bottom || bounds.left < inner.left-1 || bounds.right > inner.right+1 || node.scrollWidth > node.clientWidth+1) throw Error(`Clipped ${record.id} ${language} ${selector}`);
          }
          const headlineBounds = card.querySelector('.headline-section').getBoundingClientRect();
          const verseBounds = card.querySelector('.scripture-section').getBoundingClientRect();
          const title = card.querySelector('.promise').getBoundingClientRect();
          const verse = card.querySelector('.scripture').getBoundingClientRect();
          if (verseBounds.top - headlineBounds.bottom < 11.9 || title.bottom > headlineBounds.bottom - 5 || verse.top < verseBounds.top + 5 || verse.bottom > verseBounds.bottom - 5) throw Error(`Overlapping or clipped text ${record.id} ${language}`);
          fonts.add(getComputedStyle(card.querySelector('.scripture')).fontSize);
        }
      }
      root.unmount();host.remove();
      if (fonts.size < 2) throw Error('Fonts did not adapt to verse lengths');
      return [...sizes];
    }, records);
    assert.equal(sizes.length, 1, 'Card size must stay constant across verses and languages');
    console.log(`PASS: ${width}px viewport; all ${records.length} translations fit; constant card size ${sizes[0]}; dynamic fonts.`);
  }
  assert.deepEqual(errors, []);
} finally {await browser.close();}
