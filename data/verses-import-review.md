> Superseded by the independent catalogs. See [catalog-review.md](catalog-review.md).

# Combined verse import review

Upload `verses-import.json`: 142 records with English, Zomi and Myanmar text. These pass the importer’s required-field, ID, duplicate and case-insensitive highlight-substring checks. The actual `admin_import_verses` database function also accepted all 142 records in a disposable local PGlite database. No production upload or activation has been performed.

## Conversion choices

Matched by Bible book, chapter and starting verse, never document row number. Kept existing English IDs and all supplied verse text verbatim. Localized references preserve original suffixes and ranges. Sources identify the supplied documents; the Zomi Bible edition is unspecified except Job 8:7, labeled ZIV. No external translation verification was performed.

Headlines that already occur in the text are retained. Otherwise an unchanged opening clause is used as the highlight. All original headlines and replacements are in `verses-highlight-changes.json`; blank replacements correspond to missing source text. Review design emphasis before activating.

## Missing Zomi text

15 records are excluded from the upload file and retained in `verses-pending.json`. Their Zomi source says “Not supplied in the source files.” No placeholder is used as scripture.

- Exodus 23:26 (`EXO-023-026`)
- Psalm 37:5 (`PSA-037-005`)
- Psalm 81:10 (`PSA-081-010`)
- Psalm 89:21 (`PSA-089-021`)
- Psalm 103:13 (`PSA-103-013`)
- Psalm 121:3 (`PSA-121-003`)
- Isaiah 60:20 (`ISA-060-020`)
- Jeremiah 15:20 (`JER-015-020`)
- Jeremiah 31:3 (`JER-031-003`)
- Jeremiah 33:3 (`JER-033-003`)
- Matthew 11:28 (`MAT-011-028`)
- Mark 11:24 (`MRK-011-024`)
- Luke 11:9 (`LUK-011-009`)
- John 14:13 (`JHN-014-013`)
- 1 Corinthians 2:9 (`1CO-002-009`)

## Different reference scope

These selections overlap but differ in verse suffix or range (English Deuteronomy 8:8–9 overlaps the supplied Zomi and Myanmar 8:9). Their supplied excerpts are retained with their actual localized references. Review these differences before activation.

| ID | Language | English reference | Localized reference |
| --- | --- | --- | --- |
| GEN-026-004 | zom | Genesis 26:4 | Piancilna 26:4b |
| GEN-026-004 | my | Genesis 26:4 | ကမ္ဘာဦး ၂၆:၄b |
| GEN-028-014 | zom | Genesis 28:14 | Piancilna 28:14b |
| GEN-028-014 | my | Genesis 28:14 | ကမ္ဘာဦး ၂၈:၁၄b |
| EXO-033-019A | my | Exodus 33:19a | ထွက်မြောက်ရာ ၃၃:၁၉ |
| LEV-020-024 | zom | Leviticus 20:24 | Siampilaibu 20:24a |
| DEU-008-008-009 | zom | Deuteronomy 8:8-9 | Thuhilhkikna 8:9 |
| DEU-008-008-009 | my | Deuteronomy 8:8-9 | တရားဟောရာ ၈:၉ |
| PSA-032-008 | my | Psalm 32:8 | ဆာလံ ၃၂:၈a |
| PSA-037-034 | zom | Psalm 37:34 | Late 37:34a |
| PRO-003-023 | my | Proverbs 3:23 | သုတ္တံ ၃:၂၃–၂၄ |
| ISA-042-006 | my | Isaiah 42:6 | ဟေရှာယ ၄၂:၆–၇ |
| ISA-044-003 | my | Isaiah 44:3 | ဟေရှာယ ၄၄:၃b |
| ISA-058-011 | zom | Isaiah 58:11 | Isaiah 58:11b |
| ISA-060-002 | my | Isaiah 60:2 | ဟေရှာယ ၆၀:၂b |
| ISA-060-018 | my | Isaiah 60:18 | ဟေရှာယ ၆၀:၁၈b |
| ISA-060-019 | zom | Isaiah 60:19 | Isaiah 60:19b |
| ISA-060-019 | my | Isaiah 60:19 | ဟေရှာယ ၆၀:၁၉b |
| ISA-065-022 | zom | Isaiah 65:22 | Isaiah 65:22b |

## Additional source selections

Excluded because there is no corresponding English entry; retained in `verses-unmatched.json`.

- zom: 1-Khang 16:34
- zom: Isaiah 41:15
- my: ရာဇဝင်ချုပ်ပထမစောင် ၁၆:၃၄
- my: ဆာလံ ၃၄:၅
- my: ဆာလံ ၃၇:၃
- my: ဆာလံ ၃၇:၂၆
- my: ဟေရှာယ ၄၁:၁၅

`verses-en.json` remains the original English-only conversion. Upload the combined file instead.
