"""Convert each supplied DOCX into its own language catalog; never merge excerpts."""
import argparse
import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZipFile

NS = {'w': 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'}
EN = ['Genesis','Exodus','Leviticus','Deuteronomy','Joshua','1 Chronicles','Job','Psalm','Proverbs','Isaiah','Jeremiah','Lamentations','Ezekiel','Nahum','Zephaniah','Matthew','Mark','Luke','John','Acts','Romans','1 Corinthians','2 Corinthians','Ephesians','Philippians','2 Thessalonians','Hebrews','1 Peter']
CODES = ['GEN','EXO','LEV','DEU','JOS','1CH','JOB','PSA','PRO','ISA','JER','LAM','EZK','NAM','ZEP','MAT','MRK','LUK','JHN','ACT','ROM','1CO','2CO','EPH','PHP','2TH','HEB','1PE']
MM = ['ကမ္ဘာဦး','ထွက်မြောက်ရာ','ဝတ်ပြုရာ','တရားဟောရာ','ယောရှု','၁ ရာဇဝင်ချုပ်','ယောဘ','ဆာလံ','သုတ္တံ','ဟေရှာယ','ယေရမိ','မြည်တမ်းစကား','ယေဇကျေလ','နာဟုံ','ဇေဖနိ','ရှင်မဿဲ','ရှင်မာကု','ရှင်လုကာ','ရှင်ယောဟန်','တမန်တော်ဝတ္ထု','ရောမ','၁ ကောရိန္သု','၂ ကောရိန္သု','ဧဖက်','ဖိလိပ္ပိ','၂ သက်သာလောနိတ်','ဟေဗြဲ','၁ ပေတရု']
ZM = ['Piancilna','Paikhiatna','Siampilaibu','Thuhilhkikna','Joshua','1-Khang','Job','Late','Paunak','Isaiah','Jeremiah','Kahla','Ezekiel','Nahum','Zefaniah','Matthai','Mark','Luke','Johan','Sawltak','Rom','1-Korin','2-Korin','Efesa','Filippi','2-Thesalon','Hebru','1-Pet']
DIGITS = str.maketrans('၀၁၂၃၄၅၆၇၈၉','0123456789')


def read_document(path):
    with ZipFile(path) as archive:
        root = ET.fromstring(archive.read('word/document.xml'))
    tables = root.findall('.//w:tbl', NS)
    if len(tables) != 1:
        raise ValueError(f'{path}: expected one verse table')
    return [[''.join(t.text or '' for t in cell.findall('.//w:t', NS))
             for cell in row.findall('w:tc', NS)]
            for row in tables[0].findall('w:tr', NS)[1:]]


def convert(path, language):
    names = dict(zip({'en': EN, 'mm': MM, 'zm': ZM}[language], CODES))
    if language == 'mm':
        names['ရာဇဝင်ချုပ်ပထမစောင်'] = '1CH'
    names = {k.translate(DIGITS): v for k, v in names.items()}
    entries, missing, titles, inventory = [], [], [], []
    for cells in read_document(path):
        if language == 'en':
            number, source_reference, _category, headline, text = cells
            reference, version = source_reference.rsplit(' (', 1)
            source = version.removesuffix(')')
        else:
            number, reference, headline, text = cells
            source = 'Judson Bible (1840) — source label in Myn.docx' if language == 'mm' else 'FGA Bible Promises - Zolai.pdf (pages 1–10), via Zomi.docx; edition unspecified'
        match = re.fullmatch(r'(.+?)\s+(\d+):(\d+)([ab]?)(?:[-–](\d+)([ab]?))?', reference.translate(DIGITS))
        if not match:
            raise ValueError(f'Unknown reference: {reference}')
        book, chapter, verse, part, end, endpart = match.groups()
        code = names[book]
        if language == 'zm' and (code, chapter, verse) == ('JOB', '8', '7'):
            source = 'ZIV — source label in Zomi.docx'
        key = f'{code}-{int(chapter):03d}-{int(verse):03d}{part.upper()}'
        if end:
            key += f'-{int(end):03d}{endpart.upper()}'
        inventory.append({'key': key, 'reference': reference})
        if not text.strip() or text.strip() == 'Not supplied in the source files.':
            missing.append({'language': language, 'source_row': number, 'reference': reference, 'headline': headline, 'reason': 'Verse text not supplied in document'})
            continue
        if not headline.strip() or len(headline) > 200:
            raise ValueError(f'{reference}: expected a short emphasis title (1–200 characters)')
        if headline.strip().casefold() == text.strip().casefold():
            raise ValueError(f'{reference}: the emphasis title must not repeat the full verse')
        # The document's Emphasis column is editorial, not a Bible quotation.
        highlight = headline
        titles.append({'language': language, 'reference': reference, 'title': headline})
        entries.append({'id': f'{language.upper()}-{key}', 'language': language,
                        'reference': reference, 'text': text, 'highlight': highlight, 'source': source})
    assert len({r['id'] for r in entries}) == len(entries)
    assert len({r['reference'].strip().lower() for r in entries}) == len(entries)
    return entries, missing, titles, inventory


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--english', type=Path, required=True)
    parser.add_argument('--myanmar', type=Path, required=True)
    parser.add_argument('--zomi', type=Path, required=True)
    parser.add_argument('--output-dir', type=Path, default=Path('data'))
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    inventories, counts, missing, titles = {}, {}, [], []
    for language, path in [('en', args.english), ('mm', args.myanmar), ('zm', args.zomi)]:
        entries, gaps, emphasis, inventory = convert(path, language)
        inventories[language] = inventory
        counts[language] = {'document_entries': len(inventory), 'importable': len(entries), 'missing_text': len(gaps)}
        missing.extend(gaps)
        titles.extend(emphasis)
        (args.output_dir / f'catalog-{language}.json').write_text(json.dumps(entries, ensure_ascii=False, indent=2) + '\n')
    english_keys = {r['key'] for r in inventories['en']}
    differences = {}
    for language in ['mm', 'zm']:
        keys = {r['key'] for r in inventories[language]}
        differences[language] = {
            'only_in_this_language': [r for r in inventories[language] if r['key'] not in english_keys],
            'english_references_not_in_this_language': [r for r in inventories['en'] if r['key'] not in keys],
        }
    report = {'counts': counts, 'reference_differences': differences, 'missing_text': missing,
              'emphasis_titles': titles, 'notes': [
                  'Each document is independent. Exact suffixes and ranges are preserved; no cross-language excerpt matching is performed.',
                  'Verse text and translation labels are supplied by the documents and have not been independently verified.',
                  'Import highlights preserve the short editorial Emphasis/title column verbatim, including titles that do not quote the verse.',
                  'Missing Zomi text is excluded, never translated or used as scripture.',
              ]}
    (args.output_dir / 'catalog-review.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(counts))


if __name__ == '__main__':
    main()
