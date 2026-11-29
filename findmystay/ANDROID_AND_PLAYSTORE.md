# Android setup & Play Store release (app/)

## android/app/src/main/AndroidManifest.xml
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
`android/app/build.gradle`: `minSdkVersion 23` and your `applicationId`.
Add your debug + Play-signing SHA-1/SHA-256 in Firebase (needed for Google sign-in).

## Edit before release
`lib/widgets.dart`: `kPlayUrl`, `kSupportEmail`, `kPrivacyUrl` (privacy policy URL is mandatory). App icon via `flutter_launcher_icons`.

## Build & upload
```
keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
# add android/key.properties + signingConfigs (flutter.dev/to/android-deploy)
flutter build appbundle --release   # build/app/outputs/bundle/release/app-release.aab
```

## Play Console checklist
Privacy policy URL · Data safety form (name, email, photos, approximate/precise location, messages, user-generated content) ·
content rating · store listing · test account for reviewers · account-deletion URL (in-app deletion is built in).
Report + block exist for listings, roommate posts, chats and profiles; review the Reports page in the admin website regularly.
