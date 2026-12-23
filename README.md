# FindMyStay

FindMyStay includes a Flutter mobile app, a React admin website, an Express API, and Firebase configuration.

| Folder | Purpose |
|---|---|
| `findmystay/` | Flutter app for flat listings, roommate posts, profiles, chat, and enquiries |
| `admin-web/` | React admin website for property management and moderation |
| `backend/` | Express API for the mobile app and admin website, with Socket.IO chat |
| `firebase/` | Firestore rules and indexes for Firebase deployment |

## App architecture and free-tier storage

- Firebase Authentication handles sign-in. The mobile app sends Firebase ID tokens to the backend for data access.
- The Render-hosted Express API reads and writes Firestore using Firebase Admin. Firestore remains persistent storage and can stay on Firebase Spark, subject to Firebase quotas.
- Socket.IO provides realtime chat; messages are also saved to Firestore so they survive API restarts and Render free-tier sleep.
- Cloudinary stores image files. The Flutter app uploads directly using an unsigned preset; the admin website uses signed uploads through the backend.
- Firebase Storage and Cloud Functions are not part of the active deployment. Existing Firebase Storage image URLs need migrating before the old bucket is disabled.
- Firestore client rules deny direct client reads and writes. Deploy them only after the backend is available; older app versions that access Firestore directly will stop working.
- Render's free web service can sleep while idle. The first request/chat after sleep may take time to reconnect. No user-uploaded file or persistent data is stored on Render's local disk.

## Requirements

- Node.js 20 or newer and npm
- Flutter and FlutterFire CLI for the mobile app
- Firebase CLI for deploying Firestore rules and indexes
- A Firebase project, a Cloudinary account, and a Render account for hosting

## 1. Configure Firebase

1. Create or select your Firebase project.
2. Enable **Authentication** providers used by the app (Email/Password, Anonymous, and Google) and create a **Firestore** database.
3. Keep the project on Spark if that is your requirement. Do not enable Firebase Storage or deploy Cloud Functions for this setup.
4. Add a Firebase **Web app** in Project settings; its web configuration is needed by the admin website.
5. Configure the Android app with FlutterFire in the mobile-app steps below.

The active Firebase CLI config and deny-all Firestore rules are in `findmystay/`. Deploy them from that folder only after the backend is deployed and reachable:

```powershell
firebase login
Set-Location findmystay
firebase use --add
firebase deploy --only firestore:rules,firestore:indexes
Set-Location ..
```

Install the Firebase CLI first if it is not already available:

```powershell
npm install --global firebase-tools
```

## 2. Configure Cloudinary

Create a Cloudinary account and an **unsigned upload preset** for the mobile app. Restrict it to image formats and a small upload limit. Set the cloud name and preset in the Flutter run command below.

For signed uploads from the admin website, the backend needs the Cloudinary cloud name, API key, and API secret. Keep the API secret only in `backend/.env`; never put it in Flutter or the admin website.

## 3. Configure and run the backend locally

From the repository root, create the local environment file:

```powershell
Set-Location backend
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

If `backend/.env` already exists, edit it rather than replacing it. Set:

| Variable | Required for | Value |
|---|---|---|
| `FIREBASE_PROJECT_ID` | Firebase Admin SDK | Your Firebase project ID |
| `GOOGLE_APPLICATION_CREDENTIALS` | Local Firebase Admin SDK access | `./serviceAccountKey.json` |
| `CLOUDINARY_CLOUD_NAME` | Admin image uploads and migration | Cloudinary cloud name |
| `CLOUDINARY_API_KEY` | Admin image uploads and migration | Cloudinary API key |
| `CLOUDINARY_API_SECRET` | Admin image uploads and migration | Cloudinary API secret |
| `PORT` | Optional | API port; defaults to `8080` |
| `ALLOWED_ORIGINS` | Optional | Comma-separated browser app origins; defaults to `http://localhost:5173` |

### Create or configure the Firebase service-account key

`GOOGLE_APPLICATION_CREDENTIALS` is **not** the key itself. It is an environment variable that tells Firebase Admin where the private-key JSON file is. The repository does not include that private file.

1. Open Firebase Console and select the same project as `FIREBASE_PROJECT_ID`.
2. Go to **Project settings** → **Service accounts** → **Firebase Admin SDK** → **Generate new private key**, then download the JSON file.
3. Move the downloaded file into the `backend` folder and rename it exactly `serviceAccountKey.json`. Its full path should be:

   ```text
   C:\Users\<your-name>\...\findmystay\backend\serviceAccountKey.json
   ```

4. In `backend/.env`, set:

   ```dotenv
   FIREBASE_PROJECT_ID=your-actual-firebase-project-id
   GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
   ```

   The example path is relative to the `backend` folder, where `npm start` runs. If you keep the JSON elsewhere, set `GOOGLE_APPLICATION_CREDENTIALS` to its full path instead; forward slashes are accepted on Windows, for example `C:/keys/findmystay-admin.json`.

5. From the `backend` folder, confirm that the file is at the expected location without displaying its contents:

   ```powershell
   Test-Path .\serviceAccountKey.json
   ```

   It must return `True`. If it returns `False`, check that the file was moved into `backend` and that Windows did not add another `.json` extension.

The project ID inside the downloaded key must match `FIREBASE_PROJECT_ID`. Treat this JSON as a password: never commit it, share it, or paste its contents into chat. Both `.env` and `serviceAccountKey.json` are ignored by Git.

Install dependencies and start the API locally:

```powershell
npm install
npm start
```

Keep the backend running. In another terminal, check its health endpoint:

```powershell
Invoke-RestMethod http://localhost:8080/health
```

It should return `ok: true`. If startup reports that it cannot read credentials, verify the key file exists and that `GOOGLE_APPLICATION_CREDENTIALS` points to the exact file.

For Flutter Web on the same computer, run the app with `--web-port=5000` and add `http://localhost:5000` to `ALLOWED_ORIGINS` (preserving any existing origins). The web app uses `http://localhost:8080` for the local API by default.

To grant admin access, first create the account by signing up in the app or adding the user under Firebase Console → **Authentication** → **Users**. The account must exist in the same Firebase project configured in `backend/.env`; this script only grants admin access and does not create accounts. Do not use the example email unless it is actually registered in your project.

From the `backend` folder, enter the exact email used for that Firebase Authentication account:

```powershell
$email = Read-Host "Enter the registered Firebase Authentication email"
node scripts/grant-admin.js $email
```

After it succeeds, sign out of the app or admin website and sign back in so the refreshed Firebase token includes the admin claim.

The backend is a separate API, not a Firebase Function. Never commit `backend/.env` or the service-account JSON.

## 4. Deploy the API to Render (free plan)

1. Push this repository to a Git provider connected to Render, then create a new **Blueprint** in Render and select the repository. Render reads [`render.yaml`](render.yaml) and configures a free Docker web service.
2. In Render's service settings, open **Environment** and add the Firebase service-account JSON as a **Secret File** named `serviceAccountKey.json`. Its mounted path must be `/etc/secrets/serviceAccountKey.json`.
3. Set the prompted variables:
   - `FIREBASE_PROJECT_ID`: your Firebase project ID (must match the service-account key).
   - `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, and `CLOUDINARY_API_SECRET`: values from Cloudinary. Keep the secret in Render, never in the app.
   - `ALLOWED_ORIGINS`: the exact production admin website origin, for example `https://your-admin-site.example`. Use comma-separated origins if there is more than one. Local development can continue using `http://localhost:5173`.
4. Deploy and wait for Render's `/health` check to pass. Copy the service URL, for example `https://findmystay-api.onrender.com`.
5. To run the Flutter app against Render, pass that URL as `API_BASE_URL` in the run/build command below. For local Android emulator use, the default is `http://10.0.2.2:8080`; for a physical device, use your computer's reachable LAN address.

Do not upload the service-account JSON into the repository or place it in a Docker image. Render free services can cold-start after inactivity; WebSocket clients reconnect, but chat may be unavailable until the service wakes.

## 5. Configure and run the admin website

In another terminal, from the repository root:

```powershell
Set-Location admin-web
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

Edit `admin-web/.env` using the Firebase Web app configuration and your local API address. If this file already exists, keep it and update only the values that need changing:

| Variable | Value |
|---|---|
| `VITE_API_URL` | `http://localhost:8080` |
| `VITE_FIREBASE_API_KEY` | Firebase Web app API key |
| `VITE_FIREBASE_AUTH_DOMAIN` | Firebase Web app auth domain |
| `VITE_FIREBASE_PROJECT_ID` | Same Firebase project ID used by the backend |
| `VITE_FIREBASE_APP_ID` | Firebase Web app ID |

Then install and start the admin website:

```powershell
npm install
npm run dev
```

Open the URL printed by Vite (normally `http://localhost:5173`) and sign in with the admin account. The Firebase web configuration is client-side configuration; **never** put the service-account JSON or Cloudinary API secret in this file.

For production, build the website with `npm run build`, host the generated `dist/` folder, and add its exact origin to Render's `ALLOWED_ORIGINS`.

## 6. Configure and run the Flutter app

From the repository root:

```powershell
Set-Location findmystay
flutterfire configure
flutter pub get
flutter run --dart-define=API_BASE_URL=https://findmystay-api.onrender.com --dart-define=CLOUDINARY_CLOUD_NAME=your-cloud-name --dart-define=CLOUDINARY_UPLOAD_PRESET=your-unsigned-preset
```

Replace the API URL and Cloudinary values with yours. For local Android emulator testing use `--dart-define=API_BASE_URL=http://10.0.2.2:8080`; Flutter Web defaults to `http://localhost:8080`. For a deployed backend, use its URL as `API_BASE_URL`. The Cloudinary preset must exist and allow unsigned image uploads. Android release and Play Store guidance is in [`findmystay/SETUP_AND_PLAYSTORE.md`](findmystay/SETUP_AND_PLAYSTORE.md).

For Flutter Web in Chrome against the deployed API, use the backend service URL (not the frontend hostname):

```powershell
flutter run -d chrome --web-port=5000 --dart-define=API_BASE_URL=https://findmystay-api.onrender.com
```

Confirm the API URL is correct by opening its `/health` endpoint; it should return `{"ok":true}`.

## 7. Migrate existing image URLs (optional)

The migration script copies old Firebase Storage images to Cloudinary and updates their Firestore URLs. It requires a working Firebase service-account key and Cloudinary API credentials in `backend/.env`. Keep the old image URLs accessible until migration is complete.

From the `backend` folder, first run a dry run:

```powershell
node scripts/migrate-storage-images.js
```

Only after reviewing the dry-run results, apply the migration:

```powershell
node scripts/migrate-storage-images.js --apply
```

## App functionality

| User | Where | What they can do |
|---|---|---|
| PG and hostel owners | Admin website | Admins add or edit properties individually or by CSV; app users can send enquiries |
| Flat owners | Flutter app | Publish a flat or room listing and request a verified badge |
| Room seekers and room providers | Flutter app → Roommates | Post that they need a room or have a room available |

The mobile app and admin website use the authenticated backend API for application data. Admin website and mobile admin actions require the Firebase custom admin claim. Cloudinary holds images; Firestore stores app records and chat history.
