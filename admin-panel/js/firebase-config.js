/**
 * js/firebase-config.js
 * ─────────────────────
 * Firebase project configuration for the global developer admin panel.
 *
 * SECURITY NOTE:
 * This Firebase config object (including apiKey) is a CLIENT-SIDE
 * identifier — it is not a secret or a privileged credential. It is
 * identical to the values already compiled into the Android APK
 * (see lib/firebase_options.dart). Security is enforced by Firestore
 * security rules at the backend, not by key secrecy.
 *
 * NEVER place a Firebase Admin SDK service account key or any
 * server-side private key in this directory.
 *
 * Project: khetala-hisab-kitab
 * Spark plan (free tier) — no paid services.
 */
export const FIREBASE_CONFIG = {
  apiKey:            'AIzaSyAH1MuAF8gcC-LPluue5Q9DAU6PvZM5nIg',
  authDomain:        'khetala-hisab-kitab.firebaseapp.com',
  projectId:         'khetala-hisab-kitab',
  storageBucket:     'khetala-hisab-kitab.firebasestorage.app',
  messagingSenderId: '578460108779',
  appId:             '1:578460108779:android:a7c51bb819616a0a8ebbae',
};

/**
 * Developer Admin Allowlist identifiers (Client-Side UX guard).
 * Server-side enforcement is guaranteed in firestore.rules.
 */
export const DEVELOPER_ADMIN_EMAILS = [
  'sauravkarki279@gmail.com',
];

export const DEVELOPER_ADMIN_UIDS = [
  'Xift2zcr5WaErySDWGpMMrmgqq73',
];
