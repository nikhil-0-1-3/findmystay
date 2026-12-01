# FindMyStay audit patch

Copy these files over the same paths in your project (the zip root = the folder that contains `backend/`, `findmystay/`, `firebase/`).

| File | Fix |
|---|---|
| backend/src/routes/mobile.js | New `POST /app/chats/:chatId/messages` HTTP fallback for sending; rating/review count now recalculated after each review; notifications for visit requests, visit updates, matches, super-likes and reviews; enquiries allowed on any admin-managed listing |
| backend/src/util.js | `notify()` now also sends an FCM push; new `push()` helper |
| backend/src/chat-service.js | Push notification to the recipient for new chat messages |
| findmystay/lib/services/chat_realtime.dart | Chat history now loads over HTTP even if the websocket can't connect; sending falls back to HTTP when the websocket is down (e.g. Render cold start) |
| findmystay/lib/screens/chat_room_screen.dart | Shows an error instead of an endless spinner when the chat can't load |
| findmystay/lib/services.dart | `reloadUser()` forces a fresh ID token so "email verified" is accepted by the backend right away |
| findmystay/android/app/src/main/AndroidManifest.xml | Location + notification permissions, `<queries>` for call / maps / email links |
| findmystay/firestore.indexes.json, firebase/firestore.indexes.json | Added (active, createdAt) indexes used when no city filter is sent |

After copying: `firebase deploy --only firestore:indexes` (from the folder containing firebase.json), restart / redeploy the backend, then `flutter run`.

## Render deployment files
| File | Change |
|---|---|
| render.yaml | Region set to Singapore (closest to India) |
| backend/Dockerfile | Runs as non-root `node` user, NODE_ENV=production |
| backend/.dockerignore | Keeps `.env` and `serviceAccountKey.json` out of the Docker build context |
| .gitignore (project root) | Prevents committing secrets / build folders |

## Demo data
| File | What it does |
|---|---|
| backend/scripts/seed-demo.js | Adds demo users, 24 listings (8 PG, 6 hostels, 6 flats, 4 rooms) with reviews, 8 roommate posts, enquiries, visit requests + chats, verification requests, reports, matches and notifications |
| backend/package.json | New scripts `npm run seed:demo` and `npm run seed:clear` |

Run from the `backend/` folder (needs the same `.env` + service-account key as the server):
```
npm run seed:demo                                  # add demo data (safe to re-run)
node scripts/seed-demo.js --for you@gmail.com      # also add chats, saved homes and notifications to YOUR account
npm run seed:clear                                 # remove all demo data again
```
Demo logins: `demo.priya@findmystay.demo`, `demo.arjun@...`, `demo.riya@...`, `demo.kabir@...`, `demo.nisha@...`, `demo.rahul@...`, `demo.ananya@...`, `demo.vikram@...`, `demo.sunita@...` (flat owner), `demo.manoj@...` (flat owner) - password `Demo@12345`.
