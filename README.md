# FGAIM · New Year Bible Verse 2027

A church verse-drawing app built with React 19, TypeScript, Vite, Tailwind CSS, Supabase Auth/PostgreSQL, Lucide, and `html-to-image` for PNG exports.

Members choose English, Myanmar, or Zomi before drawing **one verse total for 2027**. Each language has its own approved list; references and excerpts do not have to match across languages. The assigned verse and language stay fixed after the draw.

## Member experience

- The home page retains **New Year Bible Verse 2027**. Guests and members without an assignment see **Get My Verse**. Members who have drawn see their existing verse card and **Share**, which opens the same format picker directly on the homepage.
- `/my-verse` requires an explicit language selection before **Draw my verse** becomes available. No language is preselected, and opening the page or selecting a language does not draw a verse.
- Returning visits, refreshes, repeated submissions, and requests for a different language return the existing assignment. There is no regenerate action or language switch for an assigned card.
- Card actions are **Share**, **Download**, and **Print**. Separate Facebook and Instagram share buttons and the `react-share` dependency have been removed.
- `/preview` is a labeled Psalm 23:1 KJV design preview and never creates a member assignment. Existing `/shared-verse` links remain readable.

Application codes are `en`, `mm`, and `zm`. The translation table retains `en`, `my`, and `zom` for compatibility; adapters also support older preferences and shared links. Profile language preferences do not change an assignment’s locked language.

## Local development

```sh
npm install
cp .env.example .env
npm run dev
```

Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` in `.env` to the project URL and public publishable/anon key. Use the root URL (`https://YOUR_PROJECT.supabase.co`) without `/rest/v1/` or `/auth/v1/`; the SDK adds those paths. Restart Vite after changing environment variables. Never put a service-role key in a Vite variable.

Without Supabase configuration, the visual site and design preview remain available, while authentication reports that member services are awaiting setup.

```sh
npm run build
npm test
```

The development server binds to `0.0.0.0` for LAN testing. A phone must use the computer’s LAN address, for example `http://192.168.1.153:5173`, rather than `localhost`. Native sharing and clipboard access require HTTPS, except for the browser’s localhost development exception; HTTP on a LAN address does not provide that exception.

## Database setup and migration order

For a fresh project, apply every file in [supabase/migrations](supabase/migrations/) in filename order using Supabase SQL Editor or the Supabase CLI. For an existing installation, apply its outstanding migrations in the same order before deploying the new UI.

| Migration | Purpose |
| --- | --- |
| `202610300001_initial.sql` | Tables, RLS, administrator functions, assignment snapshots, and immutability. |
| `202611070001_social_auth_profiles.sql` | Profile creation for social sign-in, including missing provider names. |
| `202612120001_chosen_language_assignment.sql` | Required language choice and one permanent assignment per member/year. Backfills existing assignment languages from profile preferences, defaulting to English when absent. |
| `202612120002_independent_language_catalogs.sql` | Separate language catalogs, single-language imports, and draws restricted to the chosen catalog. Retires the merged pool. |
| `202612120003_editorial_emphasis_titles.sql` | Short editorial title validation and correction of catalog and assigned-card headlines from the supplied documents. |

**The independent-catalog migration deactivates the old merged pool. New draws resume after the independent entries are imported, reviewed, and activated.** Existing assignments remain available.

Run the **entire** editorial-title migration, including `begin;` through `commit;`. Its approved title data and assignment-trigger changes now live inside one self-contained `DO` statement, with no temporary-table dependency. The correction can safely be retried. Its notice reports how many catalog titles and assigned cards were corrected.

### Administrator account and imports

There is no default administrator username or password. Register and verify a normal account, find its UUID in Supabase Auth, and grant access through the trusted SQL Editor:

```sql
insert into public.admin_users(user_id)
values ('ADMIN_AUTH_USER_UUID')
on conflict (user_id) do nothing;
```

Sign in with that account and open `/admin`. Upload the independent JSON files below, or CSV with the same columns as [the import template](public/verse-import-template.json). Review the cards and activate approved entries. Reimporting an ID updates its catalog content and deactivates it until reviewed and activated again. Invalid rows reject the import transaction.

The application does not automatically seed or activate production scripture. Members can draw only from active, complete entries in their chosen language. Legacy merged entries remain available for historical previews but cannot be reactivated.

## Independent verse catalogs

The supplied English, Myanmar, and Zomi DOCX files differ in references and excerpt scope. Each is converted independently; no missing translations are fabricated and no scripture is machine translated.

| Language | App code | Import file | Prepared entries |
| --- | --- | --- | --- |
| English | `en` | [catalog-en.json](data/catalog-en.json) | 157 |
| Myanmar | `mm` | [catalog-mm.json](data/catalog-mm.json) | 162 |
| Zomi | `zm` | [catalog-zm.json](data/catalog-zm.json) | 144 |

The Zomi document contains 159 entries; 15 have no supplied verse text and are excluded. See [catalog-review.md](data/catalog-review.md) and [catalog-review.json](data/catalog-review.json) for missing text, reference differences, and source labels. Older merged review reports are historical.

Each import record uses these fields:

| Field | Meaning |
| --- | --- |
| `id` | Stable unique ID prefixed `EN-`, `MM-`, or `ZM-`, such as `EN-GEN-012-002`. |
| `language` | `en`, `mm`, or `zm`. |
| `reference` | The reference for that language’s excerpt. |
| `text` | The supplied full verse/excerpt text. |
| `highlight` | The source document’s short editorial Emphasis/title. |
| `source` | The supplied translation/source label. |

The same reference can appear in different language catalogs. Duplicate IDs or references within a language are rejected. Each record needs only its own language’s text, title, and source.

To regenerate the files from the supplied documents:

```sh
python3 scripts/convert_verse_documents.py \
  --english /path/to/Eng.docx \
  --myanmar /path/to/Myn.docx \
  --zomi /path/to/Zomi.docx
```

The default output directory is `data`; use `--output-dir` to choose another directory. Review generated catalogs and reports before importing.

### Editorial emphasis titles

`highlight`, stored as `highlighted_phrase`, is a short emphasis heading, such as **A Great Nation**. It is not the whole verse or an automatically extracted first sentence. The converter preserves the source document’s Emphasis/title column verbatim.

Titles must be nonempty, at most 200 characters, and different from the full verse. They can summarize the message and do not need to be literal substrings of the verse.

Migration `202612120003_editorial_emphasis_titles.sql` updates import validation and repairs existing catalog and assignment headlines by matching the exact language and verse text against the approved document data. It preserves verse wording, IDs, references, chosen languages, activation status, and assignment counts. Unknown or edited verse text is left untouched. Assignment immutability is restored within the same correction statement.

Existing matching records do not need reimporting to receive corrected titles. Refresh the website after running the migration. The corrected catalog files supply titles for future imports. Historical migrations retain their original validation; apply the full migration sequence on fresh installations.

## Verse card, export, and sharing

Onscreen cards retain fixed **9:16 Instagram Story proportions**: 360 × 640 CSS pixels, scaled down for narrow screens. The main Download action exports a **1080 × 1920** PNG. Longer content changes font sizes rather than card dimensions.

Share opens a format picker with a preview and these export sizes:

| Format | Ratio | PNG dimensions |
| --- | --- | --- |
| Story (default) | 9:16 | 1080 × 1920 |
| Portrait feed | 4:5 | 1080 × 1350 |
| Square | 1:1 | 1080 × 1080 |

Each format refits the complete headline and verse into separate sections. Feed and Square use compact spacing and crop the decorative background to fill the frame. The selected image can be shared or downloaded from the picker; the member’s assignment and onscreen card stay the same.

The headline and verse have separate reserved sections, independently measured fonts, a divider, and a 12-pixel layout gap. Fitting reruns when content, width, or loaded fonts change, with room for cursive glyphs and Myanmar combining marks. The old card-top content and “A promise to carry with you” subtitle are removed.

An original ivory-paper watercolor background combines abstract blue washes, olive botanical accents, mountains, and a warm sun. It is a separate decorative image layer so the full artwork survives PNG export. Cards use navy text and the existing church logo in the footer. See [the artwork prompt and provenance](docs/verse-background-prompt.md); the asset is [verse-paper-watercolor.jpg](public/assets/verse-paper-watercolor.jpg). The home page retains the supplied church and sky photography.

**Share** prepares the selected format as a PNG `File` before enabling **Share image**, so the native share call happens directly from the final click. It uses `navigator.canShare({ files })` and `navigator.share({ files })` when supported. The device/browser determines which sharing destinations appear; the app cannot force Facebook or Instagram to accept the image or detect which destination is selected to change its format afterward. Members choose the format before opening the device’s share menu. A successful native share does not require a manual download first. Where file sharing is unavailable, the fallback copies the verse, reference, and public website link. **Download** saves the PNG; **Print** isolates the verse card.

Sharing and clipboard access require a secure context. Browser/OS support varies, so verify the actual production URL on target devices. Font families have system fallbacks; test the approved Myanmar text and loaded fonts before release.

## Authentication and redirects

Enable email/password and **Confirm email** in Supabase Auth. Configure production SMTP, rate limits, a minimum password length of 12, and leaked-password protection where available.

Google and Facebook sign-in use Supabase OAuth. The app returns to `/login`, then sends authenticated members to `/my-verse`. Login, email verification, and password reset callbacks are built from `window.location.origin`; the website domain is not hardcoded.

- Enable the required provider in Supabase Auth and store provider secrets there. Only the two public Vite environment variables belong in the client build.
- For Google, configure a web OAuth client and register the Supabase callback shown in the provider dashboard as an authorized redirect URI in Google Cloud.
- For Facebook, configure Facebook Login and the Supabase callback in Meta’s Valid OAuth Redirect URIs. Complete provider requirements for public access before testing outside the app’s test roles.
- The social-profile migration supplies missing names as `Member` and `—`; members can edit them on their profile.

Set Supabase Auth’s **Site URL** to the deployed origin and add these exact paths to its **Redirect URLs** for every environment in use:

```text
https://YOUR_SITE/login
https://YOUR_SITE/my-verse
https://YOUR_SITE/login?reset=1
```

Allow the corresponding local `/login`, `/my-verse`, and password-reset URLs during development. For phone testing, allow the LAN-origin URLs too. The phone must return to the LAN host rather than the computer’s `localhost`.

The temporary deployment is `https://newyear-bible.vaphualstudio.workers.dev`. The planned production origin is `https://www.newyearbible.fgaim.church`. Once the custom domain and HTTPS work, change the Site URL and allow its three redirect URLs above. Keep temporary/development redirects while those environments remain in use. Website sessions are stored separately per origin, so users sign in again after a domain change.

Google Cloud’s redirect URI stays the **Supabase provider callback**, rather than the website’s `/login` route. Switching website domains alone does not require an application code change.

Session readiness is independent of profile loading. Profiles load separately with cancellation and a 15-second timeout, so a delayed profile response cannot indefinitely block protected pages on “Preparing your space…”.

## Hosting on Cloudflare

Build with `npm run build` and deploy `dist/` as a static SPA. Provide `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` **at build time**; setting variables after the bundle is built does not configure that bundle.

Configure client-route fallback so direct visits to `/login`, `/my-verse`, `/admin`, and `/shared-verse` serve `/index.html`. For Cloudflare Workers Static Assets, use:

```json
{
  "assets": {
    "directory": "./dist",
    "not_found_handling": "single-page-application"
  }
}
```

Rebuild and redeploy after source or build-environment changes. Building locally does not update the deployed Cloudflare app.

## Security and persistence

`assign_verse_2027(chosen_language)` derives identity from `auth.uid()`, verifies email, takes a per-member/year advisory lock, and returns an existing assignment before considering a new draw. A unique `(user_id, year)` constraint provides an additional concurrency safeguard. The no-argument overload only retrieves an existing assignment; it cannot create a draw without a language choice.

New draws sample active entries from the chosen language’s catalog and store its reference, language, and translation snapshot. Catalog locks keep imports and snapshot creation consistent. Existing multilingual snapshots remain readable. Different members may receive the same verse; exclusive distribution is not enabled.

Catalog edits or deactivation do not change assigned cards. Referenced users/verses cannot be deleted, and a trigger rejects assignment updates/deletes during ordinary member and administrator operations. The editorial-title migration is an explicit database-owner correction limited to headings.

RLS restricts profile and assignment reads to their owner. Profile column grants allow edits to names and language preferences. Catalog/administrator functions use an empty search path and explicit administrator checks. Clients have no direct catalog or assignment write grants and cannot grant themselves administrator access. Database-owner access remains trusted and must not be exposed to clients.

## Verification

`npm test` runs database tests serially in one process using PGlite and the actual migrations. Coverage includes authentication, RLS/grants, administrator authorization, duplicate assignment stability, language locking/backfills, independent imports of all 463 records, exact text/reference preservation, title validation, and headline-only correction of legacy/current assignments. It also executes the self-contained correction block outside the migration’s outer transaction and verifies safe retries and restored immutability. PGlite serializes requests; verify independent multi-connection contention against the target Supabase project before release.

For browser regression checks, start Vite in one terminal:

```sh
npm run dev -- --host 127.0.0.1 --port 5175
```

Then run the relevant scripts in another terminal:

```sh
node tests/oauth.browser.mjs
node tests/language-choice.browser.mjs
node tests/independent-admin.browser.mjs
node tests/sharing.browser.mjs
node tests/card-layout.browser.mjs
node tests/portrait-export.browser.mjs
node tests/social-formats.browser.mjs
```

The scripts use Playwright, use installed Google Chrome by default on macOS, and accept `CHROME_PATH` for another executable. Elsewhere, install Playwright Chromium if needed with `npx playwright install chromium`.

OAuth/account/admin/share APIs are mocked in their regression checks; they do not perform real provider logins or publish shares. Language-choice tests cover selection rows, homepage states, double submissions, retries, and refresh/login preservation. Layout/export checks use all prepared catalog entries independently at desktop/mobile widths, with additional narrow-mobile layout checks. PNG export checks render the longest verses and verify dimensions and visible content. The social-format regression fits all 463 records in Story, Feed, and Square and renders nine actual PNGs across the three languages and formats. Sharing checks cover format choices, filenames, image downloads, export retries, native sharing, cancellation, and clipboard fallback.

Before release, verify real signup, email confirmation, Google/Facebook login as enabled, password reset, remembered sessions, logout, all three language draws, permanent assignment behavior, member denial from administration, card downloads, printing, and native sharing on the production URL.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| `relation "approved_verse_emphasis" does not exist` | Replace the old SQL Editor query with the entire updated `202612120003_editorial_emphasis_titles.sql` and rerun. The current script has no temporary table. |
| `verse_assignments.language_code` contains null values | Use the updated `202612120001_chosen_language_assignment.sql`. It backfills every unassigned language, including rows without a profile, before enforcing `NOT NULL`. |
| Missing approved text, highlight, or source during import | Use the independent catalog files and current single-language template after applying all migrations. Each record needs `language`, `text`, `highlight`, and `source`. |
| “The church is preparing the 2027 verse collection” | Confirm that approved entries are imported and active in the chosen language. The retired merged pool is excluded from new draws. |
| Phone loads the home page but fails after Google login | Check the final host without copying token/query fragments. Allow the LAN/deployed callback in Supabase; a phone cannot reach the computer through `localhost`. |
| Deployed routes are blank or return a server error | Verify Cloudflare SPA fallback, build-time Supabase variables, deployed bundle freshness, and the Supabase redirect allow list. |
| Sharing is unavailable or copies text instead | Use HTTPS and check file-sharing support on that browser/OS. Download remains available when native image sharing is unsupported. |
| Headline still shows the full verse | Apply the editorial-title migration and refresh. An edited/unrecognized verse body requires review because the repair intentionally matches exact approved text. |
