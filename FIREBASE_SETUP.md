# Ganv Rental - Firebase and Release Setup

This document records the external configuration required by the Flutter app. Never commit private keys, service-account JSON files, keystores, or passwords.

## Existing project values found in the repository

- Firebase project ID: `gav-rental`
- Android application ID used by the Android build workflow: `com.ganvrental.ganvrental`
- Cloudinary cloud name: `wmepxrge`
- Cloudinary unsigned upload preset name: `ganv_rental_upload`
- Image upload code uses Cloudinary; Firebase Storage is not currently used.

The checked-in `google-services.json` contains the Android package `com.ganvrental.ganvrental`, but its OAuth client list is currently empty. Google Sign-In will not work until the Firebase/Google OAuth setup below is completed and the updated file is committed.

## Firebase Console checklist

1. Open the Firebase project `gav-rental`.
2. In Authentication -> Sign-in method, enable **Email/Password**.
3. Enable **Google** as a sign-in provider and save.
4. In Project settings -> Your apps -> Android app, confirm the package name is exactly `com.ganvrental.ganvrental`.
5. Add the SHA-1 and SHA-256 certificate fingerprints for the signing certificate used by the APK. Add debug fingerprints for local testing and the final release certificate fingerprints for release builds.
6. Download the refreshed `google-services.json` after enabling Google and adding fingerprints. Replace the repository root file `google-services.json`. Confirm it contains an OAuth client entry for the Android app and a Web client ID.
7. Create/confirm a Cloud Firestore database in Native mode. Choose the database location carefully; it cannot be changed later.
8. Review and publish `firestore.rules` only after the pending rule changes have been approved and tested. The repository copy is not automatically deployed to Firebase.
9. Deploy the checked-in composite index configuration with `firebase deploy --only firestore:indexes` from the repository root after Firebase CLI login. The owner booking detail query filters by both `ownerId` and `listingId`.
10. Do not deploy `firestore.rules` until the rule changes needed for booking deletion and booking-create validation have been reviewed and explicitly approved.

## Cloudinary checklist

1. Confirm cloud name `wmepxrge` is the intended Cloudinary account.
2. Confirm upload preset `ganv_rental_upload` exists and is configured as **unsigned** because the mobile app uploads without a server-side signature.
3. Restrict allowed formats and file size in the preset as well as in the app.
4. Do not put the Cloudinary API secret in Flutter code or GitHub.

## Stable Android release signing

The release APK must keep the same signing certificate across updates. If every CI run uses a newly generated debug keystore, users may be unable to install an update over the previous APK.

Create one release keystore and store its values only as GitHub Actions repository secrets. Do not paste them into chat or commit them:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

The build workflow must decode this keystore and sign each release APK with it before publishing the direct `.apk` asset. Keep a secure offline backup of the keystore; losing it can prevent future in-place updates.

## Notifications

The current app updates booking status in Firestore, so the My Bookings screen can show the new status while connected. Push notifications when the app is closed are not configured yet. That requires Firebase Cloud Messaging plus a trusted server-side trigger (for example, Cloud Functions). Confirm the billing plan and approve this separately before enabling server-side functions.

## Never share

Do not send passwords, OAuth client secrets, Firebase service-account private keys, Cloudinary API secrets, or keystore files in chat. Use Firebase Console and GitHub Actions secrets directly.
