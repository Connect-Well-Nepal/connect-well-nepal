# Connect Well Nepal release checklist

This branch targets Flutter web and Android. The repository has no native iOS project. Treat older setup notes and feature checklists as historical. Do not put an Agora certificate or token in Flutter, HTML, a build argument or Git.

## Before connecting an existing project

1. Rotate the previously committed Agora certificate and invalidate old access. Enable certificate authentication. Check the vendor console for unexpected use. Removing a file from the branch leaves it in Git history.
2. Start with an isolated Firebase staging project. Enable email/password and Google authentication, Firestore, Storage, Functions, Secret Manager and Hosting. Use the same project for the clients and backend. Add the staging domain in Firebase Auth. Register the Android package from the Gradle file with the correct signing fingerprints and place its Firebase configuration at `android/app/google-services.json`. Confirm the actual bucket name.
3. Back up the database and storage. Audit historical admin flags, verified clinicians, appointment participants, old conversations and shared download links. The old rules allowed self-verification and overly broad reads. Remove invalid verifications and investigate potential prior access before importing any data. The new rules use the Firebase Auth custom claim `admin: true` for the reviewer. Set it only from a trusted admin environment and sign in again. An administrator must review each applicant's license before approval. Existing verified clinicians should confirm their hours. No published days means no bookings.
4. Review the privacy and terms text, medical content, support contacts, account deletion process, clinical escalation, consent, vendor agreements, retention and data residency with the organization. An operator needs to monitor the private Firestore deletionRequests collection. The app queues requests. It does not erase medical records automatically. Clinic fees are informational. No payment processor, prescription service or automated diagnosis is connected.
5. Install Flutter 3.38.5, the Android SDK, JDK 17, Node 22 and Firebase CLI. Set `PROJECT` to the staging project ID. Review costs, set budgets and add abuse monitoring before opening access.

## Build and test

From the repository root run the following commands.

```sh
flutter pub get
flutter analyze
flutter test
npm ci --prefix functions
firebase emulators:exec --project demo-connect-well --only firestore "npm test --prefix functions"
```

Integration tests use only the local emulator and synthetic records. Without FIRESTORE_EMULATOR_HOST the Node suite skips the database cases. For a local browser, run Auth, Firestore and Functions emulators with project demo-connect-well. Use dummy credentials in functions/.secret.local and functions/.env.local. The emulator cannot establish a real media session with dummy keys.

```sh
firebase emulators:start --only auth,firestore,functions --project demo-connect-well
# In another terminal
flutter run -d chrome --dart-define=LOCAL_CLINIC=true --dart-define=FIREBASE_PROJECT_ID=demo-connect-well --dart-define=FIREBASE_API_KEY=demo-only --dart-define=VISITS_URL=http://127.0.0.1:5011/demo-connect-well/asia-south1/visits
```

## Staging rollout

Create functions/.env.PROJECT_ID (substitute the actual project ID) with AGORA_APP_ID set to the public ID of the rotated project. The certificate goes in Secret Manager only.

```sh
firebase functions:secrets:set AGORA_CERTIFICATE --project "$PROJECT"
firebase deploy --only firestore,storage,functions:visits --project "$PROJECT"
```

Use a maintenance window for upgrades. Stop old writes before migration. Do not open bookings while existing reservations remain unresolved. Older visits without startMs appear in History. Use trusted application default credentials to check outstanding legacy records from the repository root.

```sh
node functions/migrate.js "$PROJECT"
# Only after reviewing the participants, time and status for this record
node functions/migrate.js "$PROJECT" --apply "$REVIEWED_VISIT_ID"
```

The default run is read-only. Naive dates are interpreted as Nepal wall time. Confirm this assumption against the original appointment. Reconcile invalid records, mismatches and overlaps manually. Re-run until no future legacy appointments remain. Applying a visit reserves both calendars atomically. Review any record containing unexpected pre-existing startMs, room or calendar data separately.

Set the following Flutter build values separately for web and Android using the matching Firebase app configuration. Keep these files outside the repository. Use the exact deployed HTTPS function URL.

```json
{
  "FIREBASE_API_KEY": "client API key",
  "FIREBASE_APP_ID": "platform app ID",
  "FIREBASE_SENDER_ID": "sender ID",
  "FIREBASE_PROJECT_ID": "project ID",
  "FIREBASE_AUTH_DOMAIN": "project.firebaseapp.com",
  "FIREBASE_BUCKET": "storage bucket",
  "VISITS_URL": "https://asia-south1-PROJECT_ID.cloudfunctions.net/visits"
}
```

```sh
flutter build web --release --dart-define-from-file=../web.json
firebase deploy --only hosting --project "$PROJECT"
flutter build apk --debug --dart-define-from-file=../android.json
# For distribution only after setting up the upload key
flutter build appbundle --release --dart-define-from-file=../android.json
```

Set storeFile (absolute path), storePassword, keyAlias and keyPassword in the ignored android/key.properties file. Verify the bundle signature. Without this file a release is unsigned. Never distribute a debug build.

## Acceptance checks on real devices

- Sign up, verify the email link, sign out and return. Test Google sign-in, reset, profile upload and account deletion requests. Review a clinician with an independent administrator.
- Publish hours, book one slot from competing patients, decline, rebook and reschedule. Verify notices in both dashboards and confirm the original slot is released only after a successful move. Verify smartphone reminders after synchronization. They are local, approximate, opt-in and can go stale if the device stays offline. There is no background push service.
- Test Android and a different browser on HTTPS with two verified accounts, real camera and microphone, a fresh certificate and a non-production visit. Test preview, denied permission, join, mute, camera off, switching, network recovery, renewal after ten minutes, chat, hang-up, return, completion and cancellation. Check a third account is excluded. Join opens ten minutes before the scheduled start and closes at the end of the 30-minute visit. Cancellation closes connected clients and prevents renewal. Issued credentials can remain valid for up to ten minutes. Evaluate immediate server-side revocation before launch.
- Confirm logs contain no patient details. Check database indexes, monitoring, backup restore and rollback. Keep restrictive rules in place if reverting the client. Review any other clients using the same Firestore or Storage project because unmatched paths are denied.
