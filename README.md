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

Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to your Supabase project URL and public publishable/anon key, then rebuild. Use the project root URL (`https://YOUR_PROJECT.supabase.co`) without `/rest/v1/` or `/auth/v1/`; the SDK adds service paths. Restart the development server after changing `.env`. Never put a service-role key in Vite variables. Without configuration, the visual site remains available, and authentication explicitly reports that member services are awaiting setup. `/preview` is a labeled design preview; it never creates an assignment.

## Supabase release setup

1. Apply all SQL files in `supabase/migrations/` in filename order in a **fresh** Supabase project using the SQL editor or Supabase CLI. Existing projects should apply the new `202611070001_social_auth_profiles.sql` migration before enabling social sign-in.
2. Enable email/password and **Confirm email** in Supabase Auth. Set the Site URL to the deployed origin and allow `/my-verse` and `/login?reset=1` as redirect URLs on that origin. Configure production SMTP, rate limits, and a minimum password length of 12. Configure leaked-password protection if available on your project.
3. Register and verify your administrator account, then add its UUID through the trusted SQL editor: `insert into public.admin_users(user_id) values ('ADMIN_AUTH_USER_UUID');`. Client users cannot grant themselves this role.
4. Open `/admin`. Fill `public/verse-import-template.json` with church-approved, licensed text, source attribution, and a highlighted phrase that occurs in each language's text. JSON and CSV use the same flat column names. Optional language reference columns localize scripture references. Upload complete records; any invalid row rejects the whole transaction. Reimport the same ID to edit translations. Reimport deactivates the verse until reviewed. Activate reviewed verses individually.
5. The application deliberately ships **no production scripture seed** because Zomi and Burmese approved translations were not provided. All three translations are required before assignment. The Psalm 23:1 KJV design preview is isolated from member assignments. No scripture is machine translated.
6. Verify signup, verification email, login, password reset, remembered session, logout, profile preference persistence, all three languages, admin denial for members, card downloads and native sharing in the production browser.

## Google and Facebook sign-in

The login and account creation screens use Supabase OAuth and return to `/login`, which sends authenticated members to `/my-verse`. Add the exact production and local `/login` URLs (for example `http://localhost:5173/login`) to Supabase Auth's redirect allow list. Canceled or failed callbacks display their error on the login screen.

- Enable [Google](https://supabase.com/docs/guides/auth/social-sign-in/auth-google) in Supabase Auth providers and configure a Google web OAuth client ID and secret. Register the Supabase callback URL shown in the dashboard as an authorized redirect URI in Google Cloud.
- Enable [Facebook](https://supabase.com/docs/guides/auth/social-sign-in/auth-facebook) in Supabase Auth providers. Create a Meta app with Facebook Login, add the Supabase callback URL to Valid OAuth Redirect URIs, and enter the App ID and App Secret in Supabase. Complete Meta’s requirements for public access before releasing login to users outside the app’s test roles.
- Keep provider secrets in Supabase; the existing two public Vite environment variables are sufficient. Apply the social profile migration so accounts without provider names can register. Missing names default to `Member` and `—`; members can edit them on their profile.
- Before release, verify both providers with new and existing accounts, Facebook email permission, canceled consent, logout, and the Remember me setting.

## Security and persistence

`assign_verse_2027()` derives identity from `auth.uid()`, verifies the email, takes a per-member transaction advisory lock, returns an existing assignment first, and samples only active, complete verses. The `(user_id,year)` unique constraint is a second concurrency safeguard. Shared catalog locks make selection and translation snapshot creation consistent with concurrent imports. Each assignment stores reference and all approved translation snapshots; catalog edits and deactivation cannot change an assigned card. Deletion of referenced users/verses is restricted to preserve assignments. A trigger rejects assignment updates and deletes even by ordinary administrator operations.

RLS permits members to read only their own profile and assignment. Column grants permit changing names/language only. Catalog and administrator operations are security-definer functions with an empty search path and explicit administrator checks. Clients receive no direct assignment or catalog write grants. A database owner remains a trusted operator who can deliberately change database rules; never expose that access.

Different members may receive the same verse. Exclusive distribution is not enabled. No regenerate operation exists.

## Hosting

Run `npm run build` and deploy `dist/` as a static SPA. Configure your host to rewrite unknown application paths to `/index.html` (see `public/_redirects`). The Supabase URL and public key must be supplied **at build time**; setting them only after the static bundle has built will not connect the app.

The card uses `html-to-image` at 3× resolution and waits for fonts. Native Web Share shares an image where supported; the fallback downloads the card for manual upload. Printing isolates the verse card. Test Burmese line wrapping with the actual approved catalog, especially long verses. Font families have system fallbacks; production can self-host licensed Google Fonts if desired.

## Verification

`npm test` uses an embedded PostgreSQL instance to execute the actual migration and test authentication checks, RLS/grants, duplicate assignment stability under queued requests, language snapshot preservation, catalog import validation, and administrator authorization. PGlite serializes requests; independent multi-connection contention should also be verified on the target Supabase project. The browser UI still needs live Supabase credentials and approved scripture for end-to-end release verification.

## Social sharing

`/my-verse` shows Facebook, Instagram, Download, and Print in that order. A social button immediately opens a dialog with image preparation progress. Once the image is ready, “Share verse image” calls the `react-share` native sharing helper directly from a fresh click. Chrome on Mac uses a “Download image and open Facebook/Instagram” action for manual attachment, even when canShare reports support. Unsupported browsers and failed native shares also show this fallback. Canceled shares, permission failures, and image generation errors produce visible feedback, with retry where appropriate. No link-only Facebook sharing is used. Existing `/shared-verse` links remain accessible.

Browsers cannot preselect Facebook or Instagram in the native chooser or upload a PNG directly into Facebook’s website composer. On unsupported browsers, users download the image and attach it manually. Actual app handoff requires phone verification.

For the sharing regression check, start `npm run dev -- --host 127.0.0.1 --port 5175`, then run `node tests/sharing.browser.mjs`. It mocks account data and OS sharing, and checks desktop/mobile dialogs, preparation, native sharing activation, download fallback, cancellation, permission errors, and preparation retries.
