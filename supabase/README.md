# Novelis Supabase AI setup

The Flutter app remains fully local when Supabase runtime values are absent. Cloud sync and AI requests require a signed-in Supabase user. AI also requires a deployed `novelis-ai` Edge Function.

## One-time database setup

1. Open the Supabase project SQL Editor.
2. Run the complete script in `supabase/setup/ai_usage.sql`.
3. Keep the `private` schema unexposed. The usage ledger has RLS enabled and is accessible only to the Edge Function's service-role client.
4. Keep the `consume_novelis_ai_quota` function executable only by `service_role`.

The SQL creates an atomic rolling 24-hour quota counter. The default free allowance is 10 AI requests per user per 24 hours. It can be adjusted on the server with `NOVELIS_FREE_DAILY_AI_LIMIT` (1–100).

## Cloud sync database setup

1. Run the complete script in `supabase/setup/cloud_sync.sql` in the SQL Editor.
2. Keep Row Level Security enabled on every `novelis_*` table. The policies restrict all rows to `auth.uid()`.
3. Do not remove the `owner_id` composite foreign keys or the sync tombstone table; they prevent cross-account data access and deleted records from reappearing on another device.

The first cloud sync asks for explicit consent before uploading local projects and manuscript content. A local owner lock prevents the same device library from silently syncing to a different account. Conflict resolution is last-updated-wins; revision snapshots are immutable and merged by ID.

## Edge Function setup

Deploy `supabase/functions/novelis-ai/index.ts` as the function named `novelis-ai`. Leave JWT verification enabled. The function validates the signed-in user, validates request sizes and action names, checks the quota, then calls the OpenAI Responses API.

Set these Edge Function secrets in Supabase:

- `OPENAI_API_KEY`: server-only OpenAI API key.
- `NOVELIS_AI_MODEL`: the exact Responses API model identifier selected for Novelis.
- `NOVELIS_FREE_DAILY_AI_LIMIT`: optional; defaults to `10`.
- `NOVELIS_PRO_DAILY_AI_LIMIT`: optional; defaults to `100` for a verified active Pro entitlement.

## Google Play Pro subscriptions

1. Run `supabase/setup/subscriptions.sql` in the Supabase SQL Editor.
2. In Google Play Console, create two auto-renewing subscriptions with product IDs `novelis_pro_monthly` and `novelis_pro_yearly`. Set the actual prices and billing periods in Play Console; the app displays the localized store prices rather than hardcoding them.
3. Enable the Google Play Android Developer API and grant its service account access to the app's subscription/order data.
4. Deploy `supabase/functions/verify-play-subscription/index.ts` as `verify-play-subscription`, keeping JWT verification enabled.
5. Set these additional Edge Function secrets:
   - `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`: the service account JSON content.
   - `GOOGLE_PLAY_PACKAGE_NAME`: `com.hzyazilim.novelis`.
   - `NOVELIS_PRO_MONTHLY_PRODUCT_ID`: optional; defaults to `novelis_pro_monthly`.
   - `NOVELIS_PRO_YEARLY_PRODUCT_ID`: optional; defaults to `novelis_pro_yearly`.

The server checks the purchase token with Google Play's subscriptions v2 API, verifies the product and expiry, acknowledges a verified purchase, and stores only a SHA-256 token hash. The client never receives the Google service-account key. The Pro entitlement is used by the AI Edge Function to apply the higher daily quota. The product IDs in `subscriptions.sql` must match the IDs created in Play Console.


Never put the OpenAI key or Supabase service-role/secret key in Flutter, Android resources, GitHub, or build arguments.

## Flutter configuration

The Flutter dependency is kept on Supabase Flutter v2 for the project's Dart 3.6 minimum; its API supports the publishable-key initializer used here. Pass the Supabase project URL and publishable key at build/run time, not as committed source:

```text
--dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
--dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

In Android Studio, add these as Flutter additional run/build arguments. The publishable key is intended for client apps; RLS and Edge Function authentication remain mandatory.

## Authentication dependency

The AI gateway requires `Supabase.instance.client.auth.currentSession`. Configure the Google provider in Supabase Auth before enabling the AI button for real users. Add this exact redirect URL to the Supabase Auth redirect allow list: `com.hzyazilim.novelis://login-callback/`. Configure the Google Web OAuth client ID and client secret in the Supabase dashboard; this repository does not contain provider credentials. Do not disable JWT verification to bypass this requirement. The app opens the OAuth browser flow and returns through the Android deep-link intent filter.

## Manuscript context and privacy

When the author taps **Öneri oluştur**, Novelis prepares a bounded context from the local project:

- Project title and description.
- Up to four recently edited chapters, with bounded excerpts.
- Fiction characters, their relationships, world notes, and timeline events.
- Nonfiction source references.

The context is limited to approximately 14,000 characters before being sent. The AI response is shown for review and is never written into the chapter automatically. Text and context are sent to the configured external AI provider for that request; authors should be told this before using the feature.

PDF scans/OCR, images, and complete-book retrieval are not part of the AI context yet.

## Cloud sync behavior

- The cloud schema mirrors projects, chapters, revisions, characters, relationships, sources, world notes, and timeline events.
- The app uploads and downloads only rows belonging to the current Supabase user.
- Local deletion tombstones propagate chapter, character, relationship, source, world-note, and timeline-event deletions to other devices.
- The first account to sync claims the local library on that device. Switching accounts is intentionally blocked to avoid leaking one user's manuscripts into another account.
- Cloud sync is opt-in and the app asks before the first upload. It does not run in the background.
