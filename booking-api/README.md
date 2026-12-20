# ConnectWell Nepal private booking test

This adds a working early-access and request flow to the existing Flutter app. It does not enable real appointments, video calls, or a public intake. It uses only email, role for early access, and a selected fictional slot for requests. Do not connect the production website or database to this test. No Firebase changes are needed.

## Local checks

- From the repository root: `node --test booking-api/worker.test.mjs` (Node 24). The described integration uses SQLite and captures outgoing email in memory; it never delivers to a real inbox.
- `flutter test --dart-define=CWN_DEMO=true test/pilot_intake_test.dart test/demo_flow_test.dart` exercises the intake and existing app UI in phone and desktop layouts.

## Configure an isolated free-account preview

1. Use Workers Free and an isolated D1 database. Copy `wrangler.example.jsonc` to `wrangler.jsonc`, provision that test database, replace the database ID, and use the exact browser preview origin (not the public landing page). Run `npx wrangler d1 migrations apply cwn-booking-private-test --local` for local work or explicitly use `--remote` only on the isolated test database after validating the configuration. Seed future fictional slots via the D1 console, with a unique ID and a UTC date in ISO format including milliseconds; past slots are hidden.
2. On Resend Free, verify an approved sender domain or subdomain. Configure `RESEND_API_KEY`, `EMAIL_FROM`, `CODE_SECRET`, `STAFF_KEY` and `TEST_EMAILS` as Worker secrets; never commit them. Both keys should be unique random secrets (at least 32 characters). `TEST_EMAILS` must be a comma-separated list of consenting/owned test inboxes. For local development use an untracked `.dev.vars` file. The API refuses to start without an allowlist.
3. Use the same Workers HTTPS URL for both builds via `--dart-define=CWN_BOOKING_API=https://your-test-worker.workers.dev` with `--dart-define=CWN_DEMO=true`. Build the existing web app with `flutter build web` and the Android variant with `flutter build apk --debug` and these flags. The app hides the new booking button unless its endpoint is explicitly set.
4. Staff can review requests via the private D1 console (bookings status and slot). A server-side staff operator can POST `{"id":"BOOKING_ID","action":"confirmed"}` (or `"declined"`) to `/v1/staff/decision` with a Bearer staff key. Never embed that key in a client. Confirmed and declined are final in this prototype. If `emailed` is false or a network error occurs, retry the same decision promptly; the email request uses a stable idempotency key.
5. Test one allowlisted address on web and a test phone. Verify the code arrives, the booking appears as pending, and the staff decision email arrives. Clean up the test rows and keep both providers on free plans. If send quotas are exhausted, email requests stop until the quota resets; do not enable overages or auto-upgrade. The API exposes at most 60 code attempts per UTC day and 3 per invited email per hour.

The landing-page links and live site are intentionally unchanged. No public launch is implied by the test. Before public use, agree on clinician availability, privacy/retention and access controls, and turn the preview into a hardened deployment rather than removing the allowlist.
