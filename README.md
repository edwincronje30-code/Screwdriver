# SA Listings — Flutter + Firebase monorepo

Two Android apps from one GitHub repo, built separately by GitHub Actions (workflow comes in a later prompt) into two separate APKs:

| Folder | App | Who uses it |
|---|---|---|
| `main_app/` | Public browsing + hidden Advertiser Portal (menu-accessible, not on the home screen flow) | Public + advertisers |
| `admin_app/` | Private monitoring app | **Owner only** — never publish this APK publicly |
| `shared/` | Dart package both apps depend on (`path: ../shared`): models, constants, SA locations loader | Build-time only |
| `firebase/` | `firestore.rules`, `storage.rules`, `firestore.indexes.json` | Deployed with Firebase CLI |
| `tools/` | `sync_locations.ps1` — copies the canonical locations JSON into both apps | Local dev |

```
Screwdriver/
  README.md
  firebase.json
  firebase/
    firestore.rules
    storage.rules
    firestore.indexes.json
  shared/
    pubspec.yaml
    assets/south_africa_locations.json   <- canonical dataset
    lib/shared.dart
    lib/src/constants/app_constants.dart
    lib/src/models/advertiser.dart
    lib/src/models/listing.dart
    lib/src/models/subscription_status.dart
    lib/src/locations/sa_locations.dart
  main_app/
    pubspec.yaml
    assets/south_africa_locations.json   <- copy (sync script)
    lib/main.dart, lib/firebase_options.dart
  admin_app/
    pubspec.yaml
    assets/south_africa_locations.json   <- copy (sync script)
    lib/main.dart, lib/firebase_options.dart
  tools/sync_locations.ps1
```

> Why duplicate the JSON into each app? Each app declares `assets/south_africa_locations.json` as its own asset, so asset loading stays simple (`rootBundle.loadString('assets/...')`, no package prefix). `shared/assets/` is the single source of truth — edit there, then run `tools\sync_locations.ps1`.

## Database schema

All `paidUntil`/`createdAt`/`updatedAt` values are Firestore **Timestamps**.

### `advertisers/{uid}` (doc id = Firebase Auth UID)
| Field | Type | Notes |
|---|---|---|
| `uid` | string | = doc id |
| `username` | string | Unique. Enforced by a `usernames/{username}` doc (see below) |
| `email` | string | Login email (Auth) |
| `businessName` | string | |
| `subscriptionStatus` | string | `active` \| `expired` \| `blocked` — **admin-only** |
| `paidUntil` | Timestamp | **admin-only** |
| `lastPaymentDate` | Timestamp | **admin-only** |
| `createdAt` | Timestamp | Set to `request.time` on create |

New accounts are forced to start `expired` with `paidUntil <= now` by the rules — nobody can self-activate.

### `usernames/{username}` → `{ uid, email }`
Firestore has no unique-constraint, so the doc **id** is the username. Registration creates this doc in the same batch as the advertiser doc; if the id already exists the batch fails → username taken. `get` is public (needed pre-login to resolve username → email); `list` is admin-only.

### `listings/{listingId}` (auto-id)
| Field | Type | Notes |
|---|---|---|
| `advertiserUid` | string | Owner = Auth UID. Immutable after create |
| `title` | string | 1–200 chars, any product/service |
| `description` | string | ≤ 10,000 chars |
| `services` | string[] | ≤ 30 tags |
| `province`, `city`, `suburb` | string | From the bundled SA dataset. `suburb` may be `""` |
| `imageUrls` | string[] | ≤ 6 Firebase Storage download URLs |
| `isActive` | bool | Advertiser-controlled on/off switch |
| `updatedAt` | Timestamp | Must equal `request.time` on create |
| `advertiserSubscriptionStatus` | string | **Server-maintained only** (see Visibility) |
| `advertiserPaidUntil` | Timestamp | **Server-maintained only** |

Storage path for images: `listings/{advertiserUid}/{listingId}/{fileName}` (images only, < 10 MB each).

### `admins/{uid}` → `{}`
Existence of this doc (or an `admin: true` custom claim) makes the user an admin. Rules deny **all client writes** to this collection, so it can only be created in the Firebase Console / Admin SDK — a user can never promote themselves.

### `locations` (optional)
The apps bundle the SA dataset as a JSON asset for instant offline cascading dropdowns. A Firestore `locations` collection is allowed by the rules (public read, admin write) only if you later want to edit the dataset without an app update.

## Visibility rule (enforced in app queries AND rules)

A listing is public **only** when all of these hold:

```
listing.isActive == true
AND advertiser.subscriptionStatus == 'active'
AND advertiser.paidUntil > now
```

Implemented in three layers:
1. **App queries:** `where('isActive', isEqualTo: true).where('advertiserSubscriptionStatus', isEqualTo: 'active').where('advertiserPaidUntil', isGreaterThan: now)` (+ province/city/suburb filters), and `Listing.isPubliclyVisible(advertiser, now)` / `Advertiser.isPaidActiveAt(now)` in the shared models.
2. **`firestore.rules`:** single-doc `get` checks the live advertiser doc via cross-document `get()`. `list`/queries use the denormalised fields (below).
3. **`storage.rules`:** image reads use cross-service `firestore.get()` to check the listing + advertiser.

### Why the denormalised fields?
Firestore rules cannot prove a cross-document `get()` for every document in a query result, so a public *list* query gated only on the advertiser doc would be rejected. The two `advertiser*` fields on the listing are copies maintained by a **Cloud Function** (to be added in a later prompt): on advertiser create/update it fans the status/`paidUntil` out to all their listings; on listing create it stamps them from the advertiser. Until that function is deployed, single-doc reads work, but public list queries return nothing — deploy the function before launching public browsing. Clients can never write these fields (rules enforce it). Note each cross-doc `get()` in rules counts as a billed Firestore read.

## Security model summary
- **Public:** read only active listings of active, paid-up advertisers. No other reads.
- **Advertiser:** read/write own advertiser doc (profile fields only — `subscriptionStatus`, `paidUntil`, `lastPaymentDate`, `email`, `createdAt` immutable to clients) and own listings; upload images only under their own Storage prefix.
- **Admin:** everything — read all advertisers/listings, set payment dates, block/unblock (`subscriptionStatus`), delete.

## Firebase setup — exact steps

Prerequisites on your PC: [Flutter](https://docs.flutter.dev/get-started/install) (≥ 3.19), [Firebase CLI](https://firebase.google.com/docs/cli), and the FlutterFire CLI:

```powershell
dart pub global activate flutterfire_cli
```

### 1. Create the Firebase project
1. [console.firebase.google.com](https://console.firebase.google.com) → **Add project** → name it (e.g. `sa-listings`), Google Analytics optional.
2. **Build → Authentication → Sign-in method → Email/Password → Enable.**
3. **Build → Firestore Database → Create database** (production mode, any region — pick the closest to South Africa, e.g. `eur-west`/`africa` if offered).
4. **Build → Storage → Get started.**

### 2. Register the two Android apps
In **Project settings → Your apps**, add **two Android apps** (the package name you pick is permanent — use your own reverse domain, e.g. `za.co.yourname.salistingspublic` and `za.co.yourname.salistingspadmin`):
- `main_app` → download `google-services.json` → put it in the `android/app/` folder generated in step 4.
- `admin_app` → same, in its own `android/app/`.

`google-services.json` is not a secret and is safe to commit (the APK signing key is what you must protect — that's the GitHub Actions step).

### 3. Generate platform folders (Flutter is not installed in every environment)
From each app folder, generate the Android scaffolding if missing. Back up `pubspec.yaml` and `lib/` first, then restore if the tool overwrites them:

```powershell
cd main_app
flutter create . --platforms=android --project-name main_app
cd ..\admin_app
flutter create . --platforms=android --project-name admin_app
```

### 4. Configure FlutterFire (per app — do both)
```powershell
cd main_app
flutterfire configure --project=<YOUR_FIREBASE_PROJECT_ID>
# select the main_app Android app when asked -> writes lib/firebase_options.dart
cd ..\admin_app
flutterfire configure --project=<YOUR_FIREBASE_PROJECT_ID>
# select the admin_app Android app -> writes lib/firebase_options.dart
```
This replaces the placeholder `firebase_options.dart` files with real config for each app. Both apps point at the **same** Firebase project/database — there is one backend, two front-ends.

### 5. Make yourself admin (bootstrap)
1. In **Authentication → Users**, add your owner account (email/password).
2. **Firestore → Create collection `admins`** → create a document whose ID is your user's UID (no fields needed).
   - Alternative: set a custom claim `{"admin": true}` with the Admin SDK — the rules accept either. The `admins` doc is simpler and needs no code.
3. Sign in with that account in `admin_app` — rules now grant admin access.

### 6. Deploy rules + indexes
From the repo root (`Screwdriver/`):
```powershell
firebase login
firebase use --add        # pick your project; creates .firebaserc (commit it)
firebase deploy --only firestore:rules,storage,firestore:indexes
```
- The first Storage deploy using `firestore.get()` will prompt to grant the Storage service account permission to read Firestore — **accept**.
- `firestore.rules`/`storage.rules` in `firebase/` are the deployed source of truth (see `firebase.json`).

### 7. Run locally
```powershell
cd main_app
flutter pub get
flutter run -d android      # or an emulator/device
cd ..\admin_app
flutter pub get
flutter run -d android
```
Both scaffolds run before Firebase is configured too — they show a setup hint instead of crashing.

### 8. Locations dataset
Already bundled: all 9 provinces → major cities/towns → suburbs (1,869 suburb entries at time of writing). Loaded once at startup via `SaLocationCatalog.loadFromAsset()` in `shared`. To edit: change `shared/assets/south_africa_locations.json`, then run:

```powershell
powershell -ExecutionPolicy Bypass -File tools\sync_locations.ps1
```

## Still to come (next prompts)
- Cloud Function syncing `advertiserSubscriptionStatus`/`advertiserPaidUntil` onto listings (also: move advertiser creation server-side).

## CI — `.github/workflows/build_apks.yml` — done
On every push to `main` (or manually via **Actions → Build APKs → Run workflow**), two parallel `ubuntu-latest` jobs build release APKs with Flutter stable (cached) + Java 17 (Temurin): `main_app` → artifact **`MainApp-APK`**, `admin_app` → artifact **`AdminApp-APK`**. Download from the finished run's **Artifacts** section.
- `google-services.json`: simplest is committing it per app at `<app>/android/app/google-services.json` (not a secret); alternatively set base64 secrets `GOOGLE_SERVICES_JSON_MAIN_B64` / `GOOGLE_SERVICES_JSON_ADMIN_B64` and the workflow decodes them (secret wins if set). Full instructions are commented at the top of the workflow file.
- Commit real `firebase_options.dart` files (from `flutterfire configure`) or the APKs build but Firebase won't initialise at runtime.
- If `android/` platform folders aren't committed, each job generates them in-runner (backing up/restoring `pubspec.yaml`, `lib/` and the manifest).
- APKs are debug-key signed until a release keystore step is added — fine for sideloading/testing, not for Google Play.

## Admin app (`admin_app/`) — done
Private owner-only app on the **same** Firebase project (configure it separately — README step 4):
- **Login:** email + password, then immediate verification that the UID is in `admins/{uid}` or has an `admin: true` claim. Non-admins are signed out instantly with "Unauthorized" (also re-checked on app start for saved sessions).
- **Dashboard:** Total / Active Paid / Expiring ≤7 Days / Expired+Blocked summary cards; filter tabs `All / Active / Expiring Soon / Expired / Blocked`; search by username, business name, email, or town (province/city/suburb from their listings).
- **Cards:** business + `@username`, location (most recent listing), `Advertiser set: Active/Inactive (n/m live)`, badge (`ACTIVE`/`EXPIRING`/`EXPIRED`/`BLOCKED`), exact countdown (`18 days, 4 hrs left` / `Expired 2 days ago`) + paid-until date.
- **Detail & payments:** **Mark as Paid (+30 Days)** extends from current `paidUntil` if still active else from today, sets `active` (preserves `blocked`), logs `lastPaymentDate`; **Custom Extend / Set Expiry** date+time picker; **Block/Unblock** toggle (unblock restores `active` if paid-up, else `expired`); payment amount prompt (optional, ZAR) recorded in `advertisers/{uid}/payments` sub-collection with paid-until-after, days added, method and timestamp — shown as the payment history log. Header updates live after each action.
- **Add Advertiser:** creates the Auth user (via a secondary Firebase app instance so the admin session is not hijacked — move to a Cloud Function later), the `advertisers/{uid}` + `usernames/{username}` docs, and an opening payment log entry, with a chosen initial paid period (0/7/30/90/365/custom days) and optional amount.
- Android: INTERNET only (`admin_app/android/app/src/main/AndroidManifest.xml`) — re-check after `flutter create` regenerates it. Rules note: `deploy firestore.rules` again — admin-create for `advertisers`/`usernames` and the `payments` sub-collection rules were added with this step.

## Main app (`main_app/`) — done
Material 3, wired to Firebase Auth/Firestore/Storage:
- **Home:** Province → City → Suburb cascades, multiple favorite locations (chips, tap to open, × to delete), prominent **View Listings**, prominent black **Black Book** card, discreet **Advertiser Login** in the app bar.
- **Listings:** public query (active + `advertiserSubscriptionStatus == 'active'` + `advertiserPaidUntil > now` + exact location), keyword/service search, heart toggle to Black Book.
- **Detail:** description, service chips, location, 6-image gallery → fullscreen lightbox (`PageView` + pinch-to-zoom `InteractiveViewer`), Save-to-Black-Book toggle.
- **Black Book:** SharedPreferences-persisted snapshots (work offline / after a listing goes inactive), tap → detail, ×/heart to remove.
- **Advertiser Portal:** username+password login (resolves via `usernames/{username}`, falls back to `username@yourapp.local`), dashboard with subscription badge (Active / Expiring Soon ≤7 days / Expired / Blocked) + `paidUntil`, per-listing Active switch (immediate Firestore update), create/edit form with cascading location, service tags, and up to 6 gallery pictures compressed (1600px, JPEG q70) before upload to `listings/{uid}/{listingId}/`.
- Android permissions (INTERNET, READ_MEDIA_IMAGES, READ_EXTERNAL_STORAGE ≤32): `main_app/android/app/src/main/AndroidManifest.xml` — re-check it after running `flutter create` (step 3 above), which may regenerate the file.
- Local data: `shared_preferences`; images: `image_picker` + `flutter_image_compress` + `path_provider` (see `main_app/pubspec.yaml`).
