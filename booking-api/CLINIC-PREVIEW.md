# Original app: web and Android private clinic preview

The platform uses the original Flutter screens, Google/email authentication, patient accounts, doctor and nurse/care-provider verification, availability calendars, booking and rescheduling, chat and Agora call screen. It retains the existing Firestore document format and visit logic. Cloudflare runs the privileged visit endpoint in place of a paid Firebase Functions deployment. The separate no-account email intake is optional and not a replacement for this app. Do not advertise the preview as publicly available clinical care.

## Free infrastructure and access

- Use an isolated **Firebase Spark** test project with Auth and Firestore. Do not attach billing. For this invite-only window, review and apply `firestore.invite-preview.rules` only to the isolated staging project. Enable email/password. Leave Google off until the project support address is approved and configured. Register the exact web test origin; for Android register the project application ID and the fingerprint of the APK signing certificate. Set the Google web client ID for Android's server-audience sign-in. Seed only consenting team test accounts; verify professional accounts using the existing approval process. A nurse uses the existing Care Provider role. Patient access does not confer permission to view someone else's visit.
- Use **Workers Free**. From the root first run `npm ci --prefix booking-api` and `npm ci --prefix functions --omit=dev`. Enable the example config’s Node compatibility flag. For the private HTTPS endpoint configure `CLINIC_FIREBASE_PROJECT`, `FIRESTORE_CLIENT_EMAIL`, `FIRESTORE_PRIVATE_KEY`, `TEST_EMAILS`, and `ALLOWED_ORIGINS`. The Worker refuses the known production project, verifies Firebase tokens for the isolated project, and admits only explicitly invited, verified email addresses. Give the service account only the Firestore data access needed inside the isolated project and store its key as a Cloudflare secret, not in a build or in chat. The existing intake's D1 and Resend settings are separate.
- **Defer audio/video in the first release.** The private preview offers online chat and, for configured clinicians, direct in-person appointments; no Agora setup or calls are required for release one. For a later release, use the existing **Agora RTC** client on the free plan that suspends service instead of billing overage. After verifying this in the project console and rotating the signing certificate, set `AGORA_APP_ID` and `AGORA_CERTIFICATE` as Worker secrets and `CWN_AGORA_FREE_TIER_VERIFIED=true`. Leave this off before verification. The certificate never reaches either client. No recording or transcription.

### Add a participating clinic to the private test

From the staging admin environment, add an `inPersonBooking` map to a verified clinician’s user document. Use fictional data for tests. Set `name`, `address`, `availableDays` (English weekday names), `availableTimeStart` and `availableTimeEnd` (24-hour Nepal time, such as `09:00` and `12:00`). Client profile edits cannot grant this option. Clinic hours exclude quick online openings, and the same calendar blocks double-booking across modes. The address is shown on an in-person request; the visit remains pending until the clinician confirms. No chat or call entry point is offered for an in-person visit.

### Invite someone to staging

1. In the isolated project, create the person's Firebase Auth user with their agreed email and a random initial password. Do not send or reuse that password. Admin creates the Firestore profile in `users/{authUid}`, sets `id` to that UID and chooses role (`patient`, `doctor`, or `careProvider`). Include name, email and both `isAdmin:false` and `isVerifiedDoctor:false`. Never mark an actual patient as an admin.
2. Add only the invited email to the private Worker test allowlist. Verify clinician eligibility separately before approving a clinician's profile.
3. Share the verified private app URL with the invitee. They set their own password using **Forgot Password** on that page. Confirm Firebase email verification before clinic actions; password reset alone is not the same as a verified email. Do not send a setup email from an unapproved sender.
4. To remove access, remove the email from the Worker list, disable the Auth user and revoke sessions, and remove the staging profile according to the test retention policy.

The website must not link its **Log in** button to the preview until the URL, reset, verified sign-in, and invitation denial have passed testing. Public signup stays closed; no real patient records.

## Client and release gates

Build both platforms with the same `--dart-define=CWN_CLINIC_PREVIEW=true`, `--dart-define=VISITS_URL=https://<private-worker>/v1/clinic`, and that platform's test `FIREBASE_* ` values. Set `CWN_GOOGLE_WEB_CLIENT_ID` to the authorized Google server client ID for Android. Do not use the sample-app build flag. Confirm exact web origins and application fingerprints. Use only fictional profiles, do not input medical notes, and do not annotate test chats with real clinical information.

Before providing an install or staging link: sign in with separate Google test accounts, approve a provider account, publish availability, book as a patient, confirm as the provider, open an allowed chat visit from Android and the browser, and verify booking, confirmation, chat, rescheduling and cancellation with synthetic records. Confirm there is no live audio/video entry point. Before enabling video in a later release, verify a two-device call, mute, camera off, leave, and call denial outside the visit window. Test-account acceptance, actual media exchange, and public-patient readiness are separate from local server tests. A public rollout needs verified clinicians and an agreed privacy and operational review.

Test locally: `node --test booking-api/*.test.mjs functions/visits.test.js`.
