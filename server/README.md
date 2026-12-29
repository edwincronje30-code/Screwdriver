# SA Listings — Gmail SMTP Mailer Server

Shared server-side email service using **Gmail SMTP** (`smtp.gmail.com`, port `465` SSL or `587` TLS) authenticated via environment variables `GMAIL_USER` and `GMAIL_APP_PASSWORD`.

Handles:
1. **Password Reset Emails** — `POST /api/send-password-reset`
2. **Contact / Problem Reports** — `POST /api/send-contact-report` → `salistings123problems@gmail.com`
3. **Proof of Payment PDFs** — `POST /api/send-proof-of-payment` → `salistings123payments@gmail.com` (recipient email is never returned to the client)
4. **Firestore `mail_outbox` Worker** — when `FIREBASE_SERVICE_ACCOUNT_JSON` is set, polls and delivers queued mail documents every 30 seconds (ideal for Firebase Spark / card-free mode).

## Setup

```bash
cd server
cp .env.example .env
# Fill in GMAIL_USER and GMAIL_APP_PASSWORD (Google Account -> Security -> App Passwords)
npm install
npm start
```

## Connecting the Mobile App

Pass your deployed mailer URL at APK build time (or in GitHub Actions):

```bash
flutter build apk --release --dart-define=MAILER_API_URL=https://your-mailer.example.com
```

Even without `MAILER_API_URL`, the app queues outgoing mail into Firestore `mail_outbox` so this worker delivers it as soon as it is running with `FIREBASE_SERVICE_ACCOUNT_JSON`.
