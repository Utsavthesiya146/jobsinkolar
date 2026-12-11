# Jobs in Kolar — Production Build & Store Deployment Guide

## 1. Ready-to-Use Android Builds

Both production-signed release artifacts have been built and verified:

- **Google Play Store App Bundle (`.aab`)**:
  `release_builds/jobs-in-kolar-v1.0.0-release.aab` (46.1 MB)
- **Direct-Install Signed Release APK (`.apk`)**:
  `release_builds/jobs-in-kolar-v1.0.0-release.apk` (46.4 MB)

### App Identifiers & Signing Details
- **App Name**: `Jobs in Kolar`
- **Android Application ID / iOS Bundle ID**: `com.jobsinkolar.app`
- **Android `minSdk` / `targetSdk`**: `24` / `35`
- **Version**: `1.0.0+2` (`versionName: 1.0.0`, `versionCode: 2`)
- **Upload Keystore**: `android/app/upload-keystore.jks`
- **Keystore Config**: `android/key.properties`
- **Upload Certificate SHA-256**: `fb334a29b1fbbd4c6603e9ae59babfe55af249a2e11d7f8c4e03f123b06a1476`

> **CRITICAL — Back up your keystore!**
> Store a copy of `android/app/upload-keystore.jks` and `android/key.properties` in a secure password manager or private cloud backup. Both files are excluded from Git via `.gitignore`. You need the same upload key to publish future updates on Google Play.

---

## 2. Publishing to Google Play Store

1. Open [Google Play Console](https://play.google.com/console/) and create an app named **Jobs in Kolar** (`com.jobsinkolar.app`).
2. Upload **`release_builds/jobs-in-kolar-v1.0.0-release.aab`** under **Production** (or **Internal testing** first to test on a device).
3. Complete the Play Console declarations:
   - **Privacy Policy URL**: `https://www.jobsinkolar.com/privacy`
   - **App Access**: Provide a demo candidate/employer email & password if Play reviewers need to test logged-in screens.
   - **Data Safety**: Declare account/auth data, resumes/files uploaded by users, and HTTPS encrypted transit.
4. For future version updates, bump `version: 1.0.0+1` -> `1.0.1+2` in `pubspec.yaml` and run:
   ```powershell
   flutter build appbundle --release
   flutter build apk --release
   ```

---

## 3. Publishing to Apple App Store (iOS)

The iOS Xcode project (`ios/`) is pre-configured for App Store submission (`com.jobsinkolar.app`, AppIcon without alpha transparency, LaunchScreen, photo/camera usage descriptions, `ITSAppUsesNonExemptEncryption = false`, Universal Links entitlements).

> **Note on Windows**: Apple requires macOS + Xcode to compile and code-sign an `.ipa` for App Store Connect.

### Option A — Build & Upload on a Mac (Recommended)
1. Copy this project folder (`jobsinkolar_app`) to a Mac with Xcode installed.
2. Run:
   ```bash
   flutter pub get
   open ios/Runner.xcworkspace
   ```
3. In Xcode:
   - Select the **Runner** target -> **Signing & Capabilities**.
   - Choose your **Apple Developer Team** (Bundle Identifier: `com.jobsinkolar.app`).
   - Select **Any iOS Device (arm64)** as the build destination.
4. Click **Product -> Archive**, then **Distribute App -> App Store Connect -> Upload**.

### Option B — Direct GitHub to TestFlight (No Local Mac Needed)

This repository includes **two** automated GitHub-to-TestFlight setups:

#### Method 1: Apple Xcode Cloud (Easiest — Zero Certificates Required)
1. Push this repo to `https://github.com/Utsavthesiya146/jobsinkolar`.
2. Open **App Store Connect -> Xcode Cloud** -> **Get Started** -> select your app (`com.jobsinkolar.app`).
3. Connect the GitHub repository `Utsavthesiya146/jobsinkolar` and grant Xcode Cloud access.
4. Choose branch `main` and action **Archive - iOS** with **TestFlight (Internal/External)** post-action.
5. `ios/ci_scripts/ci_post_clone.sh` is already included, so Xcode Cloud automatically installs Flutter, runs `flutter pub get`, and uploads builds straight to TestFlight without `.p12` or `.mobileprovision` files.

#### Method 2: GitHub Actions Auto-Upload (`.github/workflows/ios-testflight.yml`)
Every push to `main` (or manual **Actions -> iOS TestFlight Release -> Run workflow**) automatically builds and uploads to TestFlight once these 6 GitHub Repository Secrets (**Settings -> Secrets and variables -> Actions**) are added:
- `APPLE_DISTRIBUTION_CERT_P12` — Base64 of your Apple Distribution `.p12` certificate
- `APPLE_DISTRIBUTION_CERT_PASSWORD` — Password for the `.p12` file
- `APPLE_PROVISIONING_PROFILE_BASE64` — Base64 of your App Store `.mobileprovision` profile for `com.jobsinkolar.app`
- `APP_STORE_CONNECT_API_KEY_ID` — Key ID from **App Store Connect -> Users and Access -> Integrations -> App Store Connect API**
- `APP_STORE_CONNECT_ISSUER_ID` — Issuer ID from the same page
- `APP_STORE_CONNECT_API_PRIVATE_KEY` — Full contents of the downloaded `AuthKey_XXXX.p8` file

*(If those 6 secrets are not set yet, the workflow still builds and attaches `JobsInKolar-unsigned-IPA` as an artifact.)*

---

## 4. Production Features Included

- **Real-time Website Sync**: Loads `https://www.jobsinkolar.com/?source=app` directly, so every job listing, application update, and employer message stays 100% synced in real time.
- **Permanent Login Session**: Enables persistent cookies, third-party cookies, and DOM storage (`localStorage` / `IndexedDB`) plus native Android `CookieManager.flush()` on every page load, URL change, and app background/pause event, and `WKWebsiteDataStore.default()` on iOS.
- **Resume & Photo Uploads**: Native Android file picker (`file_picker`) and iOS `WKWebView` file picker support `<input type="file">` for PDF/DOCX resumes and profile photos.
- **Resume/Document Downloads**: Downloads documents with session support and opens the native share/save sheet.
- **Smart Link Routing**: Opens `tel:`, `mailto:`, `sms:`, `whatsapp:` / `wa.me`, and Google Maps in native apps, external web links in an in-app browser sheet, and normalizes `jobsinkolar.com` links to `www.jobsinkolar.com`.
- **Offline Recovery & Smooth UX**: Branded splash overlay with zero white flash, slim top loading progress bar, Android double-back exit protection, iOS swipe-back navigation, and automatic reload when internet returns.

