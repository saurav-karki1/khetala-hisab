# docs/ADMIN_PANEL_PLAN.md — Global Developer Admin Panel: Architecture & Implementation Plan

> **Status:** PLANNING (Corrected to Global Developer Admin Architecture) — awaiting approval before implementation.
> **Last updated:** 2026-10-25

---

## 1. Architectural Audit of Existing System

An audit of the current repository, `admin-panel/` implementation, `firestore.rules`, and synchronization data model reveals why the previous design was limited to a single household and what must be updated to support a **Global Developer Admin Panel**:

### 1.1 Existing Limitations Identified

1. **`firestore.rules` rejects cross-household reads:**
   - Root `/households/{householdId}` has `allow list: if isSignedIn() && resource.data.owner_uid == request.auth.uid;`.
   - Subcollections (`workers`, `work_entries`, `payment_entries`, `audit_events`, `sync_metadata`) have `allow read: if isMember(householdId);`.
   - **Audit finding:** If a developer signs in with their developer Google account, Firestore security rules strictly block them from listing all households and block reading any subcollections of households where they are not explicitly registered in `/households/{householdId}/members/{uid}`.
2. **`admin-panel/js/auth.js` is single-household hardwired:**
   - `findOwnerHouseholdId(uid)` explicitly queries `collection(db, 'households')` where `owner_uid == uid` with `limit(1)`.
   - `verifyOwnerRole(uid, householdId)` enforces that the user has `role == 'owner'` in that single household's members subcollection.
   - **Audit finding:** The frontend immediately crashes or redirects to `access-denied.html` if the logged-in user is not the owner of a local household document.
3. **`admin-panel/dashboard.html` & Views lack multi-tenancy:**
   - The shell binds to one `householdId`.
   - There is no Household Directory, Household Selector, or multi-tenant switching mechanism.
4. **Current Status:**
   - **The current implementation does NOT support global developer administration.** It was designed as a single-household owner panel.

---

## 2. Global Developer Admin Objectives

A lightweight, private, web-based **Global Developer Admin Panel** that serves as an operational back-office for the entire *Digital Khetala Hisab-Kitab* platform:

1. **Single Developer Identity:** One private developer authentication login controlled by the system developer.
2. **Global Household Directory:** After authentication, the developer can view all registered households/users across the application (including the mother's farm, relatives, and any future onboarding users).
3. **Household Inspection:** The developer can select any household to inspect its active workers, work ledgers, payment history, running balances, cross-device conflicts, and device sync watermarks.
4. **Strictly Read-Only (Phase 1):** The developer cannot accidentally or intentionally alter, inject, or delete financial records.
5. **Preserve User Isolation:** Regular mobile app users remain strictly isolated; an app user can never read or query any household other than their own.
6. **Backend-Enforced Authorization:** Developer privileges are enforced directly in Cloud Firestore Security Rules, not solely in client-side JavaScript.
7. **Zero Cost / Spark Tier Preserved:** No Cloud Functions, no paid extensions, and no billable services. Rules and query patterns must operate strictly within the 50,000 document reads/day free tier.
8. **Extensibility:** The data access layer and security rules must cleanly accommodate future authorized administrative updates (e.g., void corrections, support fixes) without structural rewrites.

---

## 3. Corrected Architecture & Security Model

```
┌────────────────────────────────────────────────────────────────────────┐
│                   Global Developer Admin Panel (Web)                   │
│          - Developer Google Sign-In (Developer UID Allowlist)          │
│          - Global Household Directory & Tenant Selector                │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
                       Firebase Auth (Developer Token)
                                    ▼
┌────────────────────────────────────────────────────────────────────────┐
│                     Cloud Firestore Security Rules                     │
│                                                                        │
│  function isDeveloperAdmin() {                                         │
│    return isSignedIn() && (request.auth.uid in ['<DEVELOPER_UID>']);   │
│  }                                                                     │
│                                                                        │
│  • Root /households:                                                   │
│    - list: allow if isDeveloperAdmin() || (owner_uid == auth.uid)      │
│    - get:  allow if isDeveloperAdmin() || isMember() || owner          │
│  • Subcollections (/workers, /work_entries, /payment_entries, etc.):    │
│    - read: allow if isDeveloperAdmin() || isMember(householdId)        │
│    - write: Developer has NO write access (read-only enforcement)      │
└───────────────────┬────────────────────────────────┬───────────────────┘
                    │                                │
            Developer Admin                    Regular Users
          (Cross-Household Read)            (Single Household Only)
                    ▼                                ▼
       ┌────────────────────────┐       ┌────────────────────────┐
       │   All Households       │       │  Own Household Only    │
       │   - Mother's Farm      │       │  - Isolated via        │
       │   - Relatives' Farms   │       │    isMember() check    │
       │   - Future Onboardings │       │                        │
       └────────────────────────┘       └────────────────────────┘
```

### 3.1 Server-Enforced Developer Authorization (`firestore.rules`)

To comply with the Firebase Spark (free) plan without paid Cloud Functions or custom claim-minting backend servers:

- **Developer UID Allowlist in `firestore.rules`:**
  A helper function `isDeveloperAdmin()` checks if `request.auth.uid` is in an authorized developer UID list:
  ```javascript
  function isDeveloperAdmin() {
    return isSignedIn() && (
      request.auth.uid in [
        'DEVELOPER_UID_PRIMARY' // Configured with the developer's Firebase Auth UID
      ]
    );
  }
  ```
- **Why this model satisfies all constraints:**
  - **Zero Quota Overhead:** Comparing `request.auth.uid` in memory costs **0 document reads**, preserving the 50,000 reads/day Spark limit.
  - **Server-Enforced:** Cannot be bypassed by tampering with frontend JavaScript or API requests.
  - **No Privileged Keys in Browser:** The web client only requires standard user-level Google OAuth. No service account JSON or Firebase Admin SDK secrets are stored or bundled in the web app.
  - **Tamper-Proof Isolation for Normal Users:** Regular app users have different UIDs; `isDeveloperAdmin()` evaluates to `false`. Their security is completely identical to the existing household isolation model.

### 3.2 Granular Rule Adjustments

| Collection Path | Read Rule (Corrected) | Write Rule (Corrected) |
|---|---|---|
| `/households/{householdId}` | `allow get: if isDeveloperAdmin() \|\| isMember(householdId) \|\| (isSignedIn() && resource.data.owner_uid == request.auth.uid);`<br>`allow list: if isDeveloperAdmin() \|\| (isSignedIn() && resource.data.owner_uid == request.auth.uid);` | `allow create, update: if ...` (Owner only; developer has NO write access in Phase 1). `allow delete: if false;` |
| `/households/{householdId}/members/{uid}` | `allow read: if isDeveloperAdmin() \|\| isMember(householdId) \|\| (isSignedIn() && request.auth.uid == uid);` | Developer cannot write. |
| `/households/{householdId}/workers/{clientId}` | `allow read: if isDeveloperAdmin() \|\| isMember(householdId);` | Developer cannot write. `allow delete: if false;` |
| `/households/{householdId}/work_types/{clientId}` | `allow read: if isDeveloperAdmin() \|\| isMember(householdId);` | Developer cannot write. `allow delete: if false;` |
| `/households/{householdId}/worker_rate_overrides/{clientId}` | `allow read: if isDeveloperAdmin() \|\| isMember(householdId);` | Developer cannot write. `allow delete: if false;` |
| `/households/{householdId}/work_entries/{clientId}` | `allow read: if isDeveloperAdmin() \|\| isMember(householdId);` | Developer cannot write. Financial fields immutable. `allow delete: if false;` |
| `/households/{householdId}/payment_entries/{clientId}` | `allow read: if isDeveloperAdmin() \|\| isMember(householdId);` | Developer cannot write. Financial fields immutable. `allow delete: if false;` |
| `/households/{householdId}/audit_events/{eventId}` | `allow read: if isDeveloperAdmin() \|\| isMember(householdId);` | Developer cannot write. Append-only preserved. `allow delete: if false;` |
| `/households/{householdId}/sync_metadata/{deviceId}` | `allow read: if isDeveloperAdmin() \|\| isMember(householdId);` | Developer cannot write. |

---

## 4. Feature Scope: Global Developer Admin Panel

### 4.1 Global Household Directory (New Screen)
- **All Households View:** Queries all registered `/households` documents.
- Displays:
  - Household Name & Unique ID.
  - Owner UID & creation/update timestamps.
  - Active device sync watermarks.
  - Quick action: **"Inspect Household"**.

### 4.2 Household Context Switcher (Global Topbar)
- Once a household is selected, a persistent dropdown in the top navigation bar allows the developer to switch between households at any time without re-authenticating.
- Clearly displays: `Active Household: [Household Name] ([ID])`.

### 4.3 Scoped Household Inspection Views
Once a household is active in the inspector:
1. **Household Overview / Dashboard:** Worker count, total active balance payable across the household, unresolved cross-device conflicts, recent sync status.
2. **Worker Directory & Running Balances:** List of workers for the selected household, computed balances (formula: `opening_balance + earnings - payments`), conflict indicators, and worker detail ledgers.
3. **Work Records Ledger:** All work entries with immutable rates and earnings captured at entry time.
4. **Payment Records Ledger:** All payment records and advance entries.
5. **Work Types & Configured Rates:** Configured work types and worker-specific rate overrides.
6. **Cross-Device Conflicts Viewer:** Inspection of conflicted entries between multiple mobile devices.
7. **Sync & Diagnostics:** Sync metadata, device IDs, last sync timestamps, pending count indicators, and quota failure logs.
8. **Audit Trail Viewer:** Complete chronological audit event log for the selected household.
9. **JSON Export & Integrity Check:** Download Firestore records for the selected household in the standard `BackupPayload` schema with SHA-256 checksum verification.
10. **Recovery Documentation:** Step-by-step restoration protocols.

---

## 5. Free-Tier Spark Plan Budget & Performance

- **Listing all households:** 1 document read per household. With 5–50 households, listing takes 5–50 reads (out of 50,000 daily allowance).
- **Inspecting a household:** Only reads documents for the selected household on demand.
- **Rule evaluation overhead:** Checking `request.auth.uid in ['...']` is evaluated in memory by the rule engine and consumes **0 document reads**.
- **Result:** Fully compatible with Firebase free Spark plan with ample headroom for normal operations.

---

## 6. Phased Implementation Plan

### Phase 2.1 — Security Rules Update (Global Read Access)
1. Add `isDeveloperAdmin()` helper function to `firestore.rules` referencing the designated developer UID.
2. Update `/households/{householdId}` rules to permit collection `list` and document `get` for `isDeveloperAdmin()`.
3. Update all 8 subcollections under `/households/{householdId}` to permit `read` for `isDeveloperAdmin()`.
4. Preserve write restrictions (developer has 0 write permissions in Phase 1).
5. Verify rule compilation with Firebase CLI.

### Phase 2.2 — Authentication & Access Guard (`admin-panel/js/auth.js`)
1. Refactor `auth.js` to replace `requireOwner()` with `requireDeveloperAdmin(onAdmin)`.
2. Verify authenticated UID against the developer configuration.
3. Redirect unauthorized users to `access-denied.html` with explicit explanation: *"Access restricted to authorized platform developer."*

### Phase 2.3 — Firestore Query Service Multi-Tenancy (`admin-panel/js/firestore.js`)
1. Add `loadAllHouseholds()` to fetch and list all registered households.
2. Ensure all existing inspection functions (`loadWorkers`, `loadWorkEntries`, `loadPaymentEntries`, `loadSyncMetadata`, etc.) accept the dynamic `householdId` from the active context.

### Phase 2.4 — Global UI & Household Switcher (`dashboard.html` & View Modules)
1. Add **Household Directory View** (`household-directory-view.js`) displaying all households in the database.
2. Add global **Household Switcher Dropdown** in the topbar.
3. Wire the selected household context into all existing inspection views (Dashboard, Workers, Work Types, Conflicts, Sync, Audit, Backup, Recovery).
4. Maintain prominent disclaimers: *"Showing cloud-synced records for [Household Name]. Local unsynced device records are not visible."*

### Phase 2.5 — Validation & Verification
1. Test developer login: verify ability to see all households and inspect records across different households.
2. Test unauthorized user login: verify non-developer account is blocked by both frontend guard and Firestore security rules.
3. Verify regular user isolation: verify that an ordinary user token cannot list households or read other households' data via Firebase Rules Simulator.
4. Verify Flutter mobile app integrity: verify no changes to `lib/` or mobile app behavior.

---

## 7. Acceptance Criteria & Test Matrix

| Area | Acceptance Test | Target Result |
|---|---|---|
| **Developer Authentication** | Developer signs in via Google OAuth on admin panel | Successfully authenticated; redirected to Household Directory |
| **Non-Developer Block** | Non-developer user signs in on admin panel | Access denied; blocked by JS guard and Firestore rules |
| **Global Household List** | Developer queries `/households` collection | Returns all registered households across all users |
| **Household Isolation** | Non-developer attempts to read another user's household or subcollections | Firestore returns `PERMISSION_DENIED` |
| **Household Inspection** | Developer selects household A, then switches to household B | All views (workers, ledger, sync) update dynamically to target household |
| **Data Integrity** | Balances computed in panel for selected household | Matches `opening_balance + earnings - payments` from ledger |
| **Read-Only Enforcement** | Any write attempt via developer token | Firestore returns `PERMISSION_DENIED` |
| **Mobile App Stability** | Run `flutter analyze` and existing test suite | 0 issues found, 292 tests pass |

---

## 8. Files to Modify (Pending Approval)

1. `firestore.rules`: Add `isDeveloperAdmin()` and permit cross-household read access for developer UID.
2. `admin-panel/js/firebase-config.js`: Add developer UID reference constant.
3. `admin-panel/js/auth.js`: Update session guard to check developer admin status instead of single household ownership.
4. `admin-panel/js/firestore.js`: Add `loadAllHouseholds()` query helper.
5. `admin-panel/dashboard.html`: Add Household Directory navigation and topbar household context switcher.
6. `admin-panel/js/views/household-directory-view.js`: New view module for browsing all households.
7. `admin-panel/access-denied.html`: Update message for developer-only panel.
8. `docs/BRAIN.md`: Track implementation status.

**Files strictly NOT modified:**
- Flutter mobile app source code (`lib/*`)
- Database schemas or Drift tables
- Dependencies (`pubspec.yaml`)
- User-level household isolation logic in mobile app
