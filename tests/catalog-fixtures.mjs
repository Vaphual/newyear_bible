import {readFile} from 'node:fs/promises';
// Give the layout tests their existing flat-field fixture shape without merging
// references or inventing translations that are absent from a language list.
export async function loadCatalogFixtures(){
  const records=[];
  for(const language of ['en','mm','zm']){
    const stored=language==='mm'?'my':language==='zm'?'zom':'en';
    const catalog=JSON.parse(await readFile(new URL(`../data/catalog-${language}.json`,import.meta.url),'utf8'));
    for(const row of catalog)records.push({id:row.id,reference:row.reference,[stored+'_text']:row.text,[stored+'_highlight']:row.highlight,[stored+'_reference']:row.reference,[stored+'_source']:row.source});
  }
  return records;
}
