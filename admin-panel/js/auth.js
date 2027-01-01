/**
 * js/auth.js
 * ──────────
 * Firebase Authentication for the Hisab Kitab Global Developer Admin Panel.
 *
 * Responsibilities:
 *  1. Initialize the Firebase app singleton.
 *  2. Export initialized `auth` and `db` singletons.
 *  3. Export `signInWithGoogle()` and `signOut()` helpers.
 *  4. Export `requireDeveloperAdmin(onAdmin, onDenied)` session guard:
 *     • Redirects unauthenticated users to /index.html.
 *     • Redirects non-developer users to /access-denied.html.
 *     • Calls onAdmin(user) when the session belongs to the developer.
 *
 * SECURITY INVARIANTS:
 *  • Client-side checks are UX-convenience guards only.
 *  • Backend authorization and strict isolation are enforced by Cloud
 *    Firestore Security Rules (firestore.rules) using the developer UID.
 *  • Zero service account keys or privileged credentials in frontend code.
 *  • Panel operates strictly in read-only mode.
 */

import { initializeApp, getApps, getApp } from
  'https://www.gstatic.com/firebasejs/10.12.0/firebase-app.js';
import {
  getAuth,
  GoogleAuthProvider,
  signInWithPopup,
  signOut as firebaseSignOut,
  onAuthStateChanged,
} from 'https://www.gstatic.com/firebasejs/10.12.0/firebase-auth.js';
import {
  getFirestore,
} from 'https://www.gstatic.com/firebasejs/10.12.0/firebase-firestore.js';

import {
  FIREBASE_CONFIG,
  DEVELOPER_ADMIN_EMAILS,
  DEVELOPER_ADMIN_UIDS,
} from './firebase-config.js';

// ── Singleton app initialization ─────────────────────────────────
const firebaseApp = getApps().length === 0
  ? initializeApp(FIREBASE_CONFIG)
  : getApp();

export const auth = getAuth(firebaseApp);
export const db   = getFirestore(firebaseApp);

// ── Google Sign-In ───────────────────────────────────────────────
const googleProvider = new GoogleAuthProvider();
googleProvider.setCustomParameters({ prompt: 'select_account' });

/**
 * Trigger a Google Sign-In popup.
 * Returns the Firebase UserCredential on success.
 */
export async function signInWithGoogle() {
  return signInWithPopup(auth, googleProvider);
}

/**
 * Sign out current user and redirect to login page.
 */
export async function signOut() {
  await firebaseSignOut(auth);
  window.location.href = '/index.html';
}

/**
 * Verify whether a Firebase User matches the developer admin allowlist.
 */
export function isUserDeveloper(user) {
  if (!user) return false;
  return (
    DEVELOPER_ADMIN_UIDS.includes(user.uid) ||
    (user.email && DEVELOPER_ADMIN_EMAILS.includes(user.email.toLowerCase()))
  );
}

// ── Session guard ────────────────────────────────────────────────

/**
 * requireDeveloperAdmin(onAdmin, onDenied)
 *
 * Enforces that the current page can only be accessed by the platform developer.
 *
 *  • If unauthenticated → redirect to /index.html
 *  • If authenticated but not in developer allowlist → call onDenied('not-developer')
 *  • If authenticated developer → call onAdmin(firebaseUser)
 *
 * @param {function} onAdmin    Called with (firebaseUser)
 * @param {function} [onDenied] Optional custom denial handler
 */
export function requireDeveloperAdmin(onAdmin, onDenied) {
  const defaultDenied = (reason, detail) => {
    const params = new URLSearchParams({ reason });
    if (detail) params.set('detail', detail);
    window.location.href = `/access-denied.html?${params.toString()}`;
  };
  const denied = onDenied ?? defaultDenied;

  onAuthStateChanged(auth, async (user) => {
    if (!user) {
      window.location.href = '/index.html';
      return;
    }

    try {
      if (!isUserDeveloper(user)) {
        denied('not-developer', `Signed in as ${user.email || user.uid}. Only authorized developer accounts can access this panel.`);
        return;
      }

      // Valid developer admin session
      onAdmin(user);
    } catch (err) {
      console.error('[auth] Developer verification failed:', err);
      denied('error', err?.message || String(err));
    }
  });
}

/**
 * Helper to display user name or email.
 */
export function getDisplayName(user) {
  return user.displayName || user.email?.split('@')[0] || 'Developer';
}
