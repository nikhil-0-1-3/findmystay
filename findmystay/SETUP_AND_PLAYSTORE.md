# FindMyStay – backend setup & Play Store release

## 1. Firebase project (one time)
1. Create a project at console.firebase.google.com and keep it on the **Spark plan**.
2. Enable **Authentication**: Email/Password, **Google**, and **Anonymous** (used for "Browse as Guest").
3. Create **Firestore**. Pick the Mumbai (`asia-south1`) or Delhi (`asia-south2`) location for Indian users. Image files are stored in Cloudinary, not Firebase Storage.
4. Create a Cloudinary unsigned upload preset limited to image formats and a small upload size.
5. Install tools, then from this folder:
   ```
   npm i -g firebase-tools && dart pub global activate flutterfire_cli
   flutter create --org com.yourcompany --project-name findmystay .
   flutterfire configure                      # writes lib/firebase_options.dart + google-services.json
   firebase deploy --only firestore:rules,firestore:indexes
   flutter pub get && flutter run --dart-define=CLOUDINARY_CLOUD_NAME=u9m2lrzz --dart-define=CLOUDINARY_UPLOAD_PRESET=findmystay_unsigned
   ```
6. Add your debug **and** Play-signing SHA-1/SHA-256 to the Android app in Firebase (needed for Google sign-in).

## 2. Spark-plan limitations
Cloud Functions are not deployed in this Spark-only setup. As a result, automatic push notifications, mutual-match creation, and server-side review-rating aggregates are unavailable. Admin listing verification uses a Firestore transaction protected by the admin custom claim. Do not deploy the `functions/` code unless you choose a Firebase plan that supports Cloud Functions.

## 3. Make yourself admin (to approve "Verified" listings)
Download a service-account key (Project settings → Service accounts), then:
```
cd functions && GOOGLE_APPLICATION_CREDENTIALS=key.json node grant_admin.js <your-uid>
```
Sign out/in once. Settings → "Admin: verification requests" appears.

## 4. Android manifest (android/app/src/main/AndroidManifest.xml)
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<queries>
  <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
  <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent>
  <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="mailto"/></intent>
</queries>
```
`android/app/build.gradle.kts`: `minSdk = 23`, your `applicationId`.
(iOS later: add `NSLocationWhenInUseUsageDescription` and `NSPhotoLibraryUsageDescription` to Info.plist.)

## 5. Edit before release
`lib/widgets.dart`: `kPlayUrl`, `kSupportEmail`, `kPrivacyUrl` (privacy policy URL is mandatory). App icon via `flutter_launcher_icons`.

## 6. Build & upload
```
keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
# add android/key.properties + signingConfigs (flutter.dev/to/android-deploy)
flutter build appbundle --release      # -> build/app/outputs/bundle/release/app-release.aab
```

## 7. Play Console checklist
Privacy policy URL; Data safety form (name, email, photos, **approximate/precise location**, messages, user-generated content);
content rating; store listing; a test account for reviewers; account-deletion URL (in-app deletion is built in).
Report + block exist for listings, chats and flatmate profiles — check `reports` in the Firebase Console regularly and act on them.
