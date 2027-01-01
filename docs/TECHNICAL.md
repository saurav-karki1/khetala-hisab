# docs/TECHNICAL.md — Architecture, Data Model, and Technical Planning

> Items marked **[CONFIRMED]** are decided. Items marked **[OPEN]** are unresolved and must not be implemented until a decision is made and recorded.
> Last updated: 2026-10-13

---

## Hard Constraints

The following constraints apply to every technical decision in this file:

- **No paid services.** The application must operate entirely on free-tier plans. No billing account may be linked. No Cloud Functions, no paid hosting, no paid database subscriptions.
- **No compromising accounting integrity to save cost.** Where free-tier limitations create gaps in backup or recovery, those gaps must be documented explicitly and clearly rather than hidden.
- **One Flutter application.** There is no separate "offline app." The single Flutter app saves records locally when offline and synchronizes them when connectivity returns.

---

## Flutter Architecture

### Layer Structure **[CONFIRMED]**

```
lib/
├── main.dart
├── app/                    # App bootstrap, routing, theme
├── core/
│   ├── constants/          # App-wide constants
│   ├── errors/             # Failure types, error handling
│   ├── extensions/         # Dart extension methods
│   └── utils/              # Date conversion, money math, validators
├── data/
│   ├── local/              # drift DAOs, database class, migrations
│   ├── remote/             # Firestore client, sync service
│   ├── repositories/       # Repository implementations
│   └── models/             # DTOs for local ↔ remote serialization
├── domain/
│   ├── entities/           # Pure business objects (no framework deps)
│   ├── repositories/       # Repository interfaces (abstractions)
│   └── usecases/           # One-operation-per-class business logic
├── presentation/
│   ├── features/           # One folder per feature screen/flow
│   └── shared/             # Reusable widgets, theme, typography
├── l10n/                   # ARB localization files
└── di/                     # Riverpod provider definitions and DI setup
```

### State Management **[CONFIRMED — Riverpod with riverpod_generator]**

Riverpod is selected over Provider:
1. **Testability:** providers can be overridden in unit tests without a widget tree — essential for testing financial calculations in isolation.
2. **Async safety:** `AsyncValue<T>` models loading/error/data states without manual null-checking.

Use `riverpod_generator` to reduce boilerplate. Do not use BLoC/Cubit.

### Routing **[CONFIRMED — go_router]**

Declarative routes; auth guards at the router level for authentication and household-membership checks.

---

## Backend and Authentication **[CONFIRMED — Firebase Free Spark Plan Only]**

### Constraint
No Firebase service requiring a billing account may be used. This explicitly excludes:
- **Cloud Functions** (requires Blaze plan) — removed from architecture.
- **Cloud Storage** (has a free tier but automated backup triggering required Functions) — removed from automated backup design.

The app uses Firebase Authentication and Cloud Firestore on the **free Spark plan** only.

### Authentication **[CONFIRMED]**
- Google Sign-In and email/password via Firebase Authentication.
- Sessions persist securely via Firebase Auth's built-in token refresh.
- `HouseholdUser.role` (OWNER | MEMBER) controls administrative access.

### Cloud Firestore — Role and Free-Tier Limits **[CONFIRMED]**
Firestore is used **solely as a multi-device sync endpoint**, not as the primary data store.

**Free Spark plan daily limits (as of 2024):**
| Resource | Free limit |
|---|---|
| Document reads | 50,000 / day |
| Document writes | 20,000 / day |
| Document deletes | 20,000 / day |
| Stored data | 1 GiB |
| Network egress | 10 GiB / month |

**For this household's expected usage** (dozens of workers, tens of records per day), these limits will not be approached for years. However:

> **[DOCUMENTED LIMITATION]** If Firestore free-tier quotas are exceeded on a given day, sync will fail with a quota error. The app must detect this error, display it as a sync failure in the status indicator, and queue records locally as `pending` until the next day's quota resets. No data is lost — all records remain in local SQLite. The user must be informed with a clear message ("Cloud sync temporarily unavailable; records saved locally").

### Firestore Security Rules
- All reads and writes require an authenticated user.
- A user may only read/write documents where `household_id` matches their authenticated household.
- OWNER-only write operations (bulk void) are enforced by a role field check in security rules. Without Cloud Functions, there is no server-side function layer — all operations are client-initiated and must be protected by Firestore rules alone.

> **[DOCUMENTED LIMITATION]** Without a server-side function layer, Firestore security rules are the only enforcement point for administrative operations. Rules must be carefully written and reviewed. A compromised client could potentially bypass UI guards — it cannot bypass Firestore rules if they are correct.

---

## Local Persistence **[CONFIRMED — drift]**

`drift` (SQLite ORM) is the **primary data store**. The app is fully functional offline from this store alone.

**Why drift over sqflite:**
- Type-safe DAOs — schema errors at compile time.
- Built-in versioned migration API.
- In-memory database for integration tests.

### Drift Database Design Principles
- One `AppDatabase` class; all tables declared there.
- Each entity has a DAO with typed query methods — no raw SQL in application code.
- `sync_status` (`pending | synced | conflict`) on every mutable table.
- `client_id` (UUID, device-generated at record creation) on every mutable table for idempotent sync.
- Schema migrations are versioned and tested; no migration may drop a financial record column without a data-preserving alternative.

---

## Data Entities and Relationships

### Entity Map

```
Household
  ├── HouseholdUser (many)        # authorized family members
  ├── Worker (many)
  │     ├── WorkEntry (many)
  │     ├── PaymentEntry (many)
  │     └── WorkerRateOverride (many)
  ├── WorkType (many)             # configurable work types
  ├── AuditEvent (many)           # append-only; never deleted
  ├── SyncMetadata                # per-device sync watermark
  └── ExportMetadata              # manual backup/export records
```

### Key Entity Schemas

#### Household
| Field | Type | Notes |
|---|---|---|
| id | UUID | Primary key |
| name | String | Business/household name for PDF headers |
| owner_user_id | UUID | FK to HouseholdUser |
| created_at | DateTime (UTC) | |

#### HouseholdUser
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| household_id | UUID | FK |
| auth_uid | String | Firebase Auth UID |
| display_name | String | |
| role | Enum | OWNER \| MEMBER |
| is_active | Boolean | |

#### Worker
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| household_id | UUID | FK |
| name | String | |
| phone | String? | Optional |
| opening_balance | Integer (paisa) | Migration entry; positive = owed to worker, negative = advance paid |
| is_active | Boolean | |
| created_at | DateTime (UTC) | |
| sync_status | Enum | pending \| synced \| conflict |
| client_id | UUID | |

#### WorkType
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| household_id | UUID | FK |
| name_en | String | English label |
| name_ne | String | Nepali label |
| default_rate | Integer (paisa) | Rate per unit; only read at entry time — not stored on entries |
| unit_label_en | String | e.g. "kg", "day" |
| unit_label_ne | String | |
| is_active | Boolean | |
| sync_status | Enum | |
| client_id | UUID | |

#### WorkerRateOverride
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| worker_id | UUID | FK |
| work_type_id | UUID | FK |
| rate | Integer (paisa) | Overrides WorkType.default_rate for this worker |
| effective_from | Date | Inclusive |
| effective_to | Date? | Null = currently active |
| sync_status | Enum | |
| client_id | UUID | |

#### WorkEntry
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| household_id | UUID | FK |
| worker_id | UUID | FK |
| work_type_id | UUID | FK |
| work_date | Date | ISO 8601 (AD) internally; converted to BS for display |
| applicable_rate | Integer (paisa) | **Captured at entry time. Never mutated. Never recomputed.** |
| work_amount | String (decimal text) | Quantity entered by user in the work type's unit |
| earnings | Integer (paisa) | Stored at entry time; see Monetary Arithmetic section |
| earnings_source | Enum | CALCULATED \| MANUAL_OVERRIDE |
| attendance_type | Enum | FULL_DAY \| PARTIAL_DAY \| MANUAL — audit label only; no auto-conversion |
| notes | String? | |
| status | Enum | ACTIVE \| VOIDED \| CORRECTED |
| void_reason | String? | Required when status = VOIDED |
| corrected_by_id | UUID? | FK to replacement WorkEntry when status = CORRECTED |
| created_at | DateTime (UTC) | |
| created_by | UUID | FK to HouseholdUser |
| sync_status | Enum | pending \| synced \| conflict |
| client_id | UUID | Device-generated UUID; idempotency key for sync |

#### PaymentEntry
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| household_id | UUID | FK |
| worker_id | UUID | FK |
| payment_date | Date | |
| amount | Integer (paisa) | Always positive; manually entered as whole rupees, stored as paisa |
| payment_type | Enum | PAYMENT \| ADVANCE \| EXCESS_RECOVERY |
| notes | String? | |
| status | Enum | ACTIVE \| VOIDED |
| void_reason | String? | |
| created_at | DateTime (UTC) | |
| created_by | UUID | FK to HouseholdUser |
| sync_status | Enum | pending \| synced \| conflict |
| client_id | UUID | |

#### AuditEvent (append-only — never updated or deleted)
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| household_id | UUID | FK |
| entity_type | String | "WorkEntry", "PaymentEntry", "Worker", etc. |
| entity_id | UUID | |
| action | Enum | CREATE \| VOID \| CORRECT \| IMPORT_RESTORE \| SYNC_CONFLICT |
| performed_by | UUID | FK to HouseholdUser |
| timestamp | DateTime (UTC) | |
| before_snapshot | JSON? | Full entity state before change |
| after_snapshot | JSON? | Full entity state after change |
| sync_status | Enum | Audit events sync to Firestore |

#### SyncMetadata
| Field | Type | Notes |
|---|---|---|
| id | UUID | One row per device |
| household_id | UUID | FK |
| device_id | String | Platform device identifier |
| last_sync_at | DateTime (UTC) | Last successful full sync |
| last_sync_status | Enum | SUCCESS \| PARTIAL \| FAILED \| QUOTA_EXCEEDED |
| pending_count | Integer | Cached count of unsynced records |
| last_error | String? | Error message from last failed sync |

#### ExportMetadata
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| household_id | UUID | FK |
| exported_at | DateTime (UTC) | When the export file was generated |
| export_type | Enum | FULL \| INCREMENTAL |
| record_count | Integer | Number of records included |
| checksum | String | SHA-256 of the export file content |
| file_name | String | Suggested file name for user reference |
| notes | String? | User-supplied label ("saved to Google Drive", etc.) |

---

## Monetary Arithmetic **[CONFIRMED]**

### Currency
- **Currency: NPR (Nepalese Rupee).**
- **Sub-unit: paisa. 1 NPR = 100 paisa.**
- All monetary amounts are stored internally as **integer paisa** to eliminate floating-point errors.

### Input Rules
- **Manually entered amounts** (payments, opening balances, manually overridden earnings): entered by the user as **whole rupees** (no paisa input required). Stored as `amount_in_rupees × 100` paisa. Display as whole rupees.
- **Rate-based calculated earnings** (optional calculate button): computed as `work_amount × applicable_rate_in_paisa`, then **rounded half-up to the nearest paisa**. Display to the nearest paisa (e.g. "रू 123.50").

### Rounding Rule **[CONFIRMED — half-up to nearest paisa]**
- Formula: `earnings_paisa = round_half_up(work_amount × applicable_rate_paisa)`
- "Half-up" means: if the sub-paisa remainder is exactly 0.5, round up.
- Example: `work_amount = 1.5 kg`, `rate = 33 paisa/kg` → `1.5 × 33 = 49.5` → rounded half-up → **50 paisa**.
- This applies **only** to calculated earnings. Manually entered earnings (MANUAL_OVERRIDE) are stored exactly as entered (whole rupees × 100).

### Display Rules
- Whole-rupee amounts (payments, opening balances, manually entered earnings): display as `रू 150` (no decimal).
- Calculated earnings stored to the paisa: display as `रू 149.50` when non-zero paisa, or `रू 150` when whole rupees.
- Balances: always show paisa precision, e.g. `रू 1,234.75 owed`.

### Balance Formula **[CONFIRMED — non-negotiable]**
```
balance = opening_balance_paisa
          + SUM(WorkEntry.earnings_paisa WHERE status = ACTIVE)
          − SUM(PaymentEntry.amount_paisa WHERE status = ACTIVE)
```
Balance is **always computed from ledger records** on demand. It is never stored as a cached field on the Worker entity.

---

## Validation Rules and Financial Invariants **[CONFIRMED]**

- **Earnings immutability:** `WorkEntry.earnings` is written once at creation and never recomputed from live rate data.
- **Rate immutability:** `WorkEntry.applicable_rate` is copied from the worker's effective rate at the moment of form submission and never updated.
- **No silent deletes:** Records are voided by setting `status = VOIDED` with a `void_reason`. Voiding always writes an `AuditEvent` with a `before_snapshot`.
- **Conflict rule:** A `sync_status = conflict` record is never auto-resolved. The balance query excludes conflicted records and flags the worker account as "balance uncertain — conflicts pending" until the owner resolves them in the admin panel.
- **Duplicate prevention (import):** On import, each record's `client_id` is checked against existing local records before inserting. A record with a matching `client_id` is skipped (logged but not re-inserted).
- **Import validation:** Every imported record is validated against schema constraints before being written to SQLite. An import that fails validation for any record is rejected in full (no partial import), and the error is shown to the user.
- **Worker Archival (Soft Retirement):** Archiving a worker sets `isActive = false` on `Worker`, preserving all financial history, payments, work entries, and balances. Active worker lists omit archived workers; archived workers can be viewed and restored at any time.
- **Worker Permanent Deletion Protection:** Only workers with ZERO financial history (0 work entries, 0 payment entries, 0 rate overrides, zero opening balance, and zero net balance) may be permanently deleted. If any financial records exist, permanent deletion is strictly blocked and archival is required.
- **Account-Owner Verification:** Permanent deletion requires explicit account-owner re-authentication (Google Sign-In reauth, email/password reauth, or explicit confirmation phrase in offline mode) before the record can be deleted.
- **Cloud Deletion Tombstones:** When a worker is permanently deleted, the deletion audit event triggers a Firestore tombstone (`is_deleted: true, is_active: false`). Remote pull services apply the tombstone and delete clean local copies without re-inserting them, preventing deleted records from ever reappearing across devices.


---

## Cloud Synchronization Design

### Sync Flow
1. On app launch and on connectivity-restored event, check for `sync_status = pending` records locally.
2. For each pending record, upsert to Firestore using `client_id` as the idempotency key.
3. On success, update local `sync_status = synced`.
4. Pull records from Firestore updated since `SyncMetadata.last_sync_at` and merge into local DB.
5. **Conflict detection:** If an incoming remote record differs from a locally modified record (both have been edited since last sync), flag the local record as `conflict`.
6. **Quota exceeded:** If Firestore returns a quota error, mark sync as `QUOTA_EXCEEDED`, store the error message, display it in the sync status indicator, and retry on next launch.
7. Update `SyncMetadata.last_sync_at` and `pending_count`.

### Idempotency Guarantee
- Every mutable record carries a `client_id` (UUID generated on the device at creation).
- Firestore upsert uses `client_id` as a match key; re-uploading an identical `client_id` is a no-op.
- The sync loop is safe to retry after partial failures.

### Sync Status UI
Status indicator in the main scaffold:
- ✓ All synced
- ⏳ N records pending
- ⚠️ Sync error (tap for details)
- 🔴 Quota exceeded — records saved locally; sync resumes tomorrow
- ⚡ Conflicts require attention

---

## Backup and Recovery Design (Free-Tier, No Cloud Functions)

> **This section replaces the previous Cloud Function–based backup design, which required a paid Firebase plan.**

### Architecture
Backups are **manual, user-initiated exports** of the local SQLite database to a structured JSON file. The user is responsible for storing the file in a location separate from the phone (e.g., Google Drive, email, USB).

> **[DOCUMENTED LIMITATION — No Automated Backups]**
> Without Cloud Functions, there is no automated server-side backup. The app cannot back up data without the user opening the app and initiating an export. The following scenarios are **not covered by this architecture** and the user must be explicitly informed:
> - The phone is lost or destroyed before the last export.
> - The user forgets to export for an extended period and then loses the phone.
>
> Mitigation: The admin panel displays the last export date prominently and warns the user with a notification if no export has been performed in the past 7 days. The app should encourage the user to export after every significant session.

### Export Process (User-Initiated)
1. Owner opens the admin panel and taps "Export / Backup Data."
2. App reads all records from local SQLite (ACTIVE + VOIDED + CORRECTED, all AuditEvents).
3. Serializes to a structured JSON file with a schema version header.
4. Computes SHA-256 checksum of the JSON content.
5. Writes `ExportMetadata` row to local SQLite (timestamp, record count, checksum, file name).
6. Presents the file to the user via the platform share sheet — the user saves it to Google Drive, email, USB, or any external location they choose.
7. Admin panel shows "Last export: [timestamp] — [N] records."

### Export File Format
```json
{
  "schema_version": 1,
  "exported_at": "2026-10-13T14:30:00Z",
  "household_id": "...",
  "checksum": "sha256:...",
  "records": {
    "workers": [...],
    "work_types": [...],
    "worker_rate_overrides": [...],
    "work_entries": [...],
    "payment_entries": [...],
    "audit_events": [...]
  }
}
```

### Import and Restore Process
1. Owner opens the admin panel and taps "Import / Restore from Backup."
2. User selects an export JSON file from their storage.
3. App reads and verifies the file's SHA-256 checksum. If mismatched, import is rejected with an error.
4. App validates every record against schema constraints. If any record fails, the entire import is rejected (no partial import).
5. App checks `client_id` on every record against existing local records. Duplicates are skipped and counted.
6. Owner reviews a summary: "N new records to import, M duplicates skipped. Proceed?"
7. Owner confirms with a two-step dialog: "This will add records to your local database. Type IMPORT to confirm."
8. Records are inserted into local SQLite. An `IMPORT_RESTORE` `AuditEvent` is written for each inserted record.
9. The app initiates a sync to propagate restored records to Firestore.

> **[DOCUMENTED LIMITATION — Import Does Not Roll Back Firestore]**
> Importing a backup restores records into the local SQLite database and then syncs them to Firestore. It does not delete or overwrite Firestore records that exist but are absent from the backup file. If Firestore contains records that were entered after the backup was made on another device, those records will be preserved and merged — this is correct behaviour. If the goal is to return Firestore to an exact backup state (e.g., rolling back accidental entries), the owner must manually void the unwanted records using the audit trail, then export and re-import if needed.

### Backup Integrity Verification (On-Demand)
1. Owner selects an export file in the admin panel.
2. App recomputes SHA-256 and compares with the embedded checksum.
3. Reports VERIFIED or CHECKSUM_MISMATCH.

### Production Gate
The app is not production-ready until an import/restore has been tested end-to-end: export created → SQLite cleared → import executed → records verified → balance recalculated and confirmed correct.

---

## Work Entry and Partial-Day Calculation

1. Always captures `work_amount` as entered by the user (raw decimal number in the work type's unit).
2. Always captures `applicable_rate` from the worker's effective rate at entry time.
3. Offers an **optional "Calculate earnings" button**: `earnings = round_half_up(work_amount × applicable_rate_paisa)`. Sets `earnings_source = CALCULATED`.
4. Allows the user to **type earnings directly** in whole rupees, stored as `entered_rupees × 100` paisa. Sets `earnings_source = MANUAL_OVERRIDE`.
5. `attendance_type` (FULL_DAY | PARTIAL_DAY | MANUAL) is a display/audit label only. No automatic fraction conversion is applied.

**[OPEN #7 — Partial-day pre-fill]** Whether PARTIAL_DAY should pre-fill `work_amount` with a specific fraction (e.g., 0.5) is not yet decided. Until decided, the user always types the amount directly. This can be added as a configurable pre-fill later without breaking any stored data.

---

## Authorization and Protected Operations

- OWNER-only operations: access admin panel, view full audit log, void/correct records, initiate export/import.
- MEMBER operations: create work entries, create payments, view worker profiles, generate PDFs.
- All destructive operations require: (1) explicit confirmation dialog describing the effect, (2) typed confirmation string.
- Authorization enforced in **Firestore security rules** (for cloud writes). Client-side UI guards are UX convenience only.

> **[DOCUMENTED LIMITATION — No Server-Side Function Layer]**
> Without Cloud Functions, there is no server-enforced multi-step operation (e.g., atomic bulk void). The client performs operations record-by-record. If the device loses connectivity mid-operation, the operation must be resumable. Each individual record write to Firestore is independently atomic; partial completions will be visible in the audit log and can be completed on retry.

---

## Localization and Calendar

- All user-facing strings in ARB files: `l10n/app_en.arb`, `l10n/app_ne.arb`.
- Flutter `intl` package for localization and number/date formatting.
- **Date storage:** ISO 8601 (Gregorian/AD) in all database fields.
- **BS display:** UI-layer conversion.
  - **[OPEN #6 — BS library]** `nepali_utils` is the candidate. Verify: (a) actively maintained, (b) covers the required BS date range, (c) handles month boundary edge cases. Fall back to a static lookup table if it fails vetting.

---

## PDF Generation

- Packages: `pdf` + `printing` (on-device generation, no server round-trip).
- **Read-only operation:** PDF generation reads from local SQLite and produces a file. It must not trigger any write, state change, or settlement.
- Generated PDFs are shared via the platform share sheet.
- PDF content: household name, worker name, date range, work entries (date, type, rate, amount, earnings), payment entries (date, amount, type), opening balance, calculated closing balance, advances/excess payments clearly labelled.

---

## Testing Strategy

| Area | Approach | When Required |
|---|---|---|
| Balance formula | Unit tests — all combinations of earnings, payments, opening balance, voids | Before any financial screen |
| Earnings calculation | Unit tests — rate × amount, half-up rounding, MANUAL_OVERRIDE | Before work entry form |
| Monetary conversion | Unit tests — rupee input → paisa storage → display | Before any monetary field |
| Rate immutability | Unit test — WorkEntry.applicable_rate never changes after create | Before work entry implementation |
| Void/correct invariants | Unit tests — balance before/after void; audit event created | Before void feature |
| Local DB operations | Integration tests with drift in-memory database | Before each DAO |
| Sync idempotency | Integration test — create record, sync, sync again; verify one Firestore document | Before sync feature |
| Conflict detection | Integration test — simulate concurrent edit; verify conflict flag | Before sync feature |
| Quota error handling | Integration test — mock quota error; verify sync fails gracefully, records stay pending | Before sync feature |
| Export integrity | Test — export, recompute checksum, verify match; tamper file, verify MISMATCH | Before export feature |
| Import validation | Test — import valid file; import invalid file; import with duplicates; verify each outcome | Before import feature |
| Import restore | E2E test — export, clear SQLite, import, verify records and balances | **Production gate** |
| PDF content | Widget/golden test — known ledger → generate PDF → assert content | Before PDF feature |
| PDF side effects | Test — generate PDF; assert no DB writes occurred | Before PDF feature |
| Offline entry | Integration test — disable network, enter records, restore network, sync | Before sync feature |

---

## Package Decisions Summary

| Package | Purpose | Status |
|---|---|---|
| `drift` | Local SQLite ORM | **[CONFIRMED]** |
| `riverpod` + `riverpod_generator` + `flutter_riverpod` | State management | **[CONFIRMED]** |
| `go_router` | Navigation | **[CONFIRMED]** |
| `firebase_auth` | Authentication | **[CONFIRMED]** |
| `cloud_firestore` | Cloud sync endpoint | **[CONFIRMED]** |
| `pdf` + `printing` | PDF generation and sharing | **[CONFIRMED]** |
| `intl` | Localization, number/date formatting | **[CONFIRMED]** |
| `nepali_utils` | BS↔AD calendar conversion | **[OPEN #6 — pending vetting]** |
| `uuid` | Client ID generation | **[CONFIRMED]** |
| `crypto` | SHA-256 checksum for export integrity | **[CONFIRMED]** |
| `connectivity_plus` | Network status monitoring for sync trigger | **[CONFIRMED]** |
| `share_plus` | Share export files and PDFs via platform share sheet | **[CONFIRMED]** |
| `file_picker` | Select import/backup file from device storage | **[CONFIRMED]** |
| `path_provider` | Locate app document directory for temporary file writing | **[CONFIRMED]** |

**Removed from previous version:** `firebase_storage`, `cloud_functions` — both require services unavailable on the free Spark plan.

No packages beyond those listed may be added without justification documented here.

---

## Known Technical Risks and Mitigations

| Risk | Severity | Status / Mitigation |
|---|---|---|
| No automated backup (Cloud Functions excluded) | High | **[DOCUMENTED LIMITATION]** — manual export with 7-day warning; user informed at setup |
| Phone loss before last export | High | **[DOCUMENTED LIMITATION]** — mitigated by Firestore sync (records exist in cloud) + manual export habit |
| Firestore quota exceeded | Medium | Detected, displayed, records queued locally; retry next day |
| Firestore data loss (accidental delete) | Medium | Import from most recent manual export; Firestore sync re-populates from SQLite |
| Floating-point monetary errors | High | **[RESOLVED]** — all amounts stored as paisa integers |
| Sync creates duplicate records | High | **[RESOLVED]** — client_id idempotency key |
| Sync conflicts silently overwrite data | High | **[RESOLVED]** — conflict flag; manual resolution required |
| Rate changes mutate historical earnings | High | **[RESOLVED]** — applicable_rate stored on WorkEntry at creation; never recomputed |
| Import restore is partial/incomplete | High | **[RESOLVED]** — all-or-nothing import; validation before any write |
| BS calendar library unmaintained | Medium | Vet `nepali_utils` before use; fallback to static table |

---

## Free-Tier Limitations Summary

This section consolidates all documented limitations of the free-tier architecture. The user must read and understand these before treating the app as production-ready.

| Limitation | Impact | User Mitigation |
|---|---|---|
| No automated backups | Data on Firestore but not in manual export is not independently backed up | Export regularly; app warns if no export in 7 days |
| Firestore quota (50K reads / 20K writes / day) | Sync may fail on unusually busy days | Records saved locally; sync resumes next day |
| No server-side function enforcement | Bulk operations are client-performed, record-by-record | Partial completions visible in audit log; resumable |
| No Cloud Storage for backup files | Backup files stored wherever the user puts them | User must store files outside the phone |
| Restoration does not roll back Firestore | Import adds/merges but does not delete Firestore records not in the backup | Void unwanted records manually via audit trail |

---

## Unresolved Decisions Requiring Input

| # | Decision | Blocking |
|---|---|---|
| 6 | **BS calendar library** — confirm `nepali_utils` is adequate and maintained | Nepali date display |
| 7 | **Partial-day pre-fill** — should PARTIAL_DAY pre-fill `work_amount` with a fraction? | Work entry UX (not a blocker for data model) |

All monetary decisions (#5, #9) are now **[CONFIRMED]** (NPR, paisa, half-up rounding).
Decisions #1–#4 (backend, state management, routing, local DB) remain **[CONFIRMED]**.
Cloud Functions and Cloud Storage are **removed** from the architecture (require paid plan).
