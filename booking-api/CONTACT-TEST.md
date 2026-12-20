# Direct contact form test (not live)

The standalone Worker accepts browser `POST /v1/contact` JSON from one configured origin:
`{"first":"Asha","last":"Sharma","email":"asha@example.test","role":"Student or patient"}`.
Roles match the homepage. It needs no external form or email delivery service. HTTP 202 and
`ok:true` means D1 accepted the inquiry; do not use “email sent” in the UI. On failure show
the response without losing the form values. Do not solicit symptoms or student records.

Before using this on a public page, configure a free D1 binding and apply the contact-only
migration from `contact-migrations`. The example expects an isolated D1 database; it
can use an already approved isolated test database if the same binding is configured.
Set `CONTACT_ORIGIN` to the exact authorized origin, and configure unique random
`CONTACT_RATE_SECRET` and `CONTACT_ADMIN_TOKEN` Worker secrets (32+ characters). Leave the
secrets out of the browser, Git, logs, and URL parameters. No changes to the clinical Worker
or its data are needed. Test only fictitious submissions until rollout is authorized.

The public API cannot read inquiries. Staff can use `GET /v1/contact/admin` with the
administrator bearer token from a secure non-browser client to read the most recent 100
inquiries. Pass the returned `nextBefore` in `?before=...` to page through older inquiries while those records are retained. Do not paste the token into files or command history. Rotate it if exposed.
The form records only name, email, role and anti-abuse metadata. IP addresses are not stored;
a keyed fingerprint resets each UTC day. It deduplicates a repeated email and role on the
same UTC day and caps unique entries per source and across the service. The scheduled
cleanup removes contact records older than 30 days. Confirm contact notice and designated
staff access before accepting submissions from the public.

Run the contract and SQL tests with Node 24:
`node --test booking-api/contact-worker.test.mjs`.
