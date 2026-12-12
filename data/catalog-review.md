# Independent verse catalogs

The documents are separate verse lists. Do not match entries by row number or force partial references/ranges to agree.

| Catalog | Document entries | Ready to import | Missing text |
| --- | ---: | ---: | ---: |
| en | 157 | 157 | 0 |
| mm | 162 | 162 | 0 |
| zm | 159 | 144 | 15 |

Files: `catalog-en.json`, `catalog-mm.json`, and `catalog-zm.json`. Each record contains only its own language. Text and references are preserved exactly from the supplied document. Version labels are supplied labels, not independently verified.

## Setup

1. Apply `supabase/migrations/202612120002_independent_language_catalogs.sql` after the chosen-language migration.
2. Deploy the rebuilt app.
3. Import each catalog through `/admin`, preview its language, and activate reviewed entries.

The migration retires the old merged catalog, so new draws pause until independent entries are activated. Existing assignments and their text stay unchanged.

Headline/highlight fields now preserve the document’s short Emphasis/title column verbatim. Editorial titles do not have to quote the verse. The complete title list is recorded in `catalog-review.json`. Apply the editorial-emphasis migration to update stored and previously assigned headlines without changing scripture text or draw identity.

## Examples of reference differences

- English Deuteronomy 8:8–9 is kept separately from Myanmar/Zomi 8:9.
- Myanmar Proverbs 3:23–24 is kept separately from English/Zomi 3:23.
- Myanmar Isaiah 42:6–7 is kept separately from English/Zomi 42:6.
- Myanmar/Zomi include 1 Chronicles 16:34 and Isaiah 41:15, which are absent from the English document.
- Myanmar additionally includes Psalm 34:5, Psalm 37:3, and Psalm 37:26.

The JSON review contains every exact reference difference, including verse suffixes such as a/b.

## Zomi entries awaiting source text

- Paikhiatna 23:26
- Late 37:5
- Late 81:10
- Late 89:21
- Late 103:13
- Late 121:3
- Isaiah 60:20
- Jeremiah 15:20
- Jeremiah 31:3
- Jeremiah 33:3
- Matthai 11:28
- Mark 11:24
- Luke 11:9
- Johan 14:13
- 1-Korin 2:9
