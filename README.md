# FGAIM · New Year Bible Verse 2027

React 19, TypeScript, Vite, Tailwind CSS, Supabase Auth/PostgreSQL, Lucide, and PNG card export. The original supplied church/sky photography and logos are used without substituting stock imagery. Images are already compact (church 376 KB, sky 81 KB); the reference sheet is not loaded by the application.

## Local development

```sh
npm install
cp .env.example .env
npm run dev
npm run build
npm test
```

Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to your Supabase project URL and public publishable/anon key, then rebuild. Never put a service-role key in Vite variables. Without configuration, the visual site remains available, and authentication explicitly reports that member services are awaiting setup. `/preview` is a labeled design preview; it never creates an assignment.

## Supabase release setup

1. Apply `supabase/migrations/202610300001_initial.sql` in a **fresh** Supabase project using the SQL editor or Supabase CLI.
2. Enable email/password and **Confirm email** in Supabase Auth. Set the Site URL to the deployed origin and allow `/my-verse` and `/login?reset=1` as redirect URLs on that origin. Configure production SMTP, rate limits, and a minimum password length of 12. Configure leaked-password protection if available on your project.
3. Register and verify your administrator account, then add its UUID through the trusted SQL editor: `insert into public.admin_users(user_id) values ('ADMIN_AUTH_USER_UUID');`. Client users cannot grant themselves this role.
4. Open `/admin`. Fill `public/verse-import-template.json` with church-approved, licensed text, source attribution, and a highlighted phrase that occurs in each language's text. JSON and CSV use the same flat column names. Optional language reference columns localize scripture references. Upload complete records; any invalid row rejects the whole transaction. Reimport the same ID to edit translations. Reimport deactivates the verse until reviewed. Activate reviewed verses individually.
5. The application deliberately ships **no production scripture seed** because Zomi and Burmese approved translations were not provided. All three translations are required before assignment. The Psalm 23:1 KJV design preview is isolated from member assignments. No scripture is machine translated.
6. Verify signup, verification email, login, password reset, remembered session, logout, profile preference persistence, all three languages, admin denial for members, card downloads and native sharing in the production browser.

## Security and persistence

`assign_verse_2027()` derives identity from `auth.uid()`, verifies the email, takes a per-member transaction advisory lock, returns an existing assignment first, and samples only active, complete verses. The `(user_id,year)` unique constraint is a second concurrency safeguard. Shared catalog locks make selection and translation snapshot creation consistent with concurrent imports. Each assignment stores reference and all approved translation snapshots; catalog edits and deactivation cannot change an assigned card. Deletion of referenced users/verses is restricted to preserve assignments. A trigger rejects assignment updates and deletes even by ordinary administrator operations.

RLS permits members to read only their own profile and assignment. Column grants permit changing names/language only. Catalog and administrator operations are security-definer functions with an empty search path and explicit administrator checks. Clients receive no direct assignment or catalog write grants. A database owner remains a trusted operator who can deliberately change database rules; never expose that access.

Different members may receive the same verse. Exclusive distribution is not enabled. No regenerate operation exists.

## Hosting

Run `npm run build` and deploy `dist/` as a static SPA. Configure your host to rewrite unknown application paths to `/index.html` (see `public/_redirects`). The Supabase URL and public key must be supplied **at build time**; setting them only after the static bundle has built will not connect the app.

The card uses `html-to-image` at 3× resolution and waits for fonts. Native Web Share shares an image where supported; the fallback copies scripture and a public home link, never account data. Printing isolates the verse card. Test Burmese line wrapping with the actual approved catalog, especially long verses. Font families have system fallbacks; production can self-host licensed Google Fonts if desired.

## Verification

`npm test` uses an embedded PostgreSQL instance to execute the actual migration and test authentication checks, RLS/grants, duplicate assignment stability under queued requests, language snapshot preservation, catalog import validation, and administrator authorization. PGlite serializes requests; independent multi-connection contention should also be verified on the target Supabase project. The browser UI still needs live Supabase credentials and approved scripture for end-to-end release verification.
