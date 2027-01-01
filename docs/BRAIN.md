# docs/BRAIN.md — Current Project State

> Keep this file concise and current. Update it after every task. Do not duplicate `PROJECT.md`.
> Last updated: 2027-01-01 — Replaced overflowing Work Type dropdown in `RecordWorkScreen` with searchable bottom sheet picker, inline Add Work Type flow with auto-select, and fixed 360px Earnings Preview row overflow.

---

## Current Status Note (2027-01-01)

- **Record Work Entry — Searchable Work Type Picker & Overflow Fix**:
  - Replaced `DropdownButtonFormField` in `lib/features/work_entries/screens/record_work_screen.dart` with a `FormField<String>` + `InputDecorator` showing a 2-line ellipsized display (title on line 1, rate/unit on line 2) so long work type names never overflow the field box.
  - Added a searchable modal bottom sheet (`_WorkTypePickerSheet`) filtering live by English name, Nepali name, and English/Nepali units, with clear button and empty/no-match states.
  - Added a pinned **Add Work Type** button inside the picker sheet that opens `/work-types/add`.
  - Updated `AddEditWorkTypeScreen` (`lib/features/work_types/screens/add_edit_work_type_screen.dart`) to pop with the saved `workTypeId`, so newly added work types auto-select on return while preserving worker/date/quantity/notes inputs.
  - Wrapped the Earnings Preview card's left column in `Expanded` with spacing to prevent horizontal overflow on narrow 360px screens.
  - Added EN/NE localization keys (`searchWorkTypes`, `noWorkTypesFound`, `noWorkTypesYet`) and regenerated localizations.
  - Added 3 widget tests in `test/features/record_work_picker_test.dart` (11/11 passing with `test/features/ui_workflows_test.dart`; `flutter analyze`: 0 issues on modified files).

- **Produce Management Temporarily Disabled in UI**: Per user decision, the Produce Management feature is **not deleted** — its screens, DAOs, PDF service, sync layer, and Schema v4 tables remain intact in the codebase for future discussion. However, all Produce imports, routes (`/produce*`), and the bottom navigation Produce tab have been **commented out** in:
  - `lib/features/shared/widgets/app_scaffold.dart` (Tab 3 restored to **Transactions**)
  - `lib/core/navigation/app_router.dart` (Tab 3 routed to `/transactions` with `workerId` query parameter support; all `/produce*` routes commented out)
  - `test/features/bottom_navigation_test.dart` (updated assertions for Transactions tab)

---

## Recent Improvements & Fixes (2026-11-15)

### Produce Management Feature (Schema v4)
- **Goal**: Add a lightweight, independent Produce Management feature to track vegetable/fruit/crop deliveries to wholesale merchants, reconcile quantities at monthly intervals, and track payment receipts without storing individual product prices or breaking worker accounting.
- **Architectural & Design Decisions (Confirmed A-D)**:
  - **A. Normalized Relational Settlement**: `ProduceDeliveryItems` holds a nullable foreign key `settlement_id` pointing to `ProduceSettlements`. `NULL` = unsettled (outstanding); non-null = settled. Avoided JSON arrays for data integrity and clean querying.
  - **B. Separate Payment Installment Table**: `ProducePaymentInstallments` links to settlements to support partial payments and full payment histories with timestamps and notes.
  - **C. Navigation**: Replaced bottom navigation Tab 3 ("Transactions") with "Produce" (`Icons.eco`). Kept worker transaction history fully accessible directly inside each Worker's Detail Screen via `/transactions?workerId=...`.
  - **D. Monthly Grouping**: Deliveries are grouped by Nepali Bikram Sambat (BS) month (e.g. "Bhadra 2081", "Ashwin 2081") using `nepali_utils`.
- **Database Schema (Version 4)**:
  - Added 5 tables in `lib/data/local/tables.dart`:
    1. `ProduceMerchants`: `id`, `household_id`, `name`, `notes`, `is_active`, `client_id`, `created_at`, `updated_at`, `sync_status`.
    2. `ProduceDeliveries`: `id`, `household_id`, `merchant_id`, `delivery_date`, `notes`, `client_id`, `created_at`, `updated_at`, `sync_status`.
    3. `ProduceSettlements`: `id`, `household_id`, `merchant_id`, `settlement_date`, `reconciled_period_label`, `agreed_amount_paisa`, `payment_status`, `notes`, `client_id`, `created_at`, `updated_at`, `sync_status`.
    4. `ProduceDeliveryItems`: `id`, `household_id`, `delivery_id`, `settlement_id` (nullable FK), `product_name`, `quantity`, `unit`, `notes`, `client_id`, `created_at`, `updated_at`, `sync_status`.
    5. `ProducePaymentInstallments`: `id`, `household_id`, `settlement_id`, `payment_date`, `amount_paisa`, `notes`, `client_id`, `created_at`, `updated_at`, `sync_status`.
  - Migration `migrateV3ToV4(m)` safely creates all 5 tables while preserving existing worker records, work types, overrides, entries, payments, and audit events.
- **UI Screens Built**:
  - `ProduceDashboardScreen`: Summary KPI cards (active merchants, unsettled deliveries, outstanding payments) and menu buttons.
  - `MerchantListScreen`: Active/archived merchant filter, unsettled count badges, quick actions.
  - `AddEditMerchantScreen`: Add and edit merchant details.
  - `MerchantDetailScreen`: 3 tabs:
    - *Monthly Deliveries*: Grouped by Nepali BS month with expandable cards and delivery item details.
    - *Settlements*: Reconciled settlements with agreed amount, received amount, remaining balance, and payment history.
    - *Unsettled Produce*: Outstanding delivery items aggregated by product and unit (e.g., "Tomato: 50 KG, 2 Bora").
  - `AddEditDeliveryScreen`: Nepali date picker, dynamic product rows, default units (KG, Gram, Piece, Bundle, Bora, Dozen) + custom units, decimal quantities.
  - `SettlementScreen`: Interactive checkbox selection of unsettled delivery items, BS date picker, agreed amount (NPR), amount received today, auto-calculated remaining balance.
  - `ProduceReportsScreen`: In-app interactive preview (`PdfPreview`), printing, and PDF sharing for all 5 report types.
- **PDF Generation Service (`ProducePdfService`)**:
  - Reuses existing cached offline `NotoSansDevanagari` fonts.
  - 5 Report Types:
    1. *Outstanding Produce PDF*: Unreconciled items only, merchant details, unit-separated totals.
    2. *Outstanding Payment PDF*: Reconciled settlements with unpaid/partial balance, payment progress bars.
    3. *Settlement Receipt PDF*: Detailed breakdown of reconciled items, agreed amount, and installment history.
    4. *All-Time Report PDF*: Complete historical record of deliveries and settlements.
    5. *Yearly Income Summary PDF*: Actual cash received per merchant in a Nepali BS year.
- **Offline & Cloud Synchronization**:
  - `SyncDao`: Pending count queries, atomic `markRecordsSynced`, and `upsertProduce*FromRemote` with foreign-key safety and financial amount protection.
  - `FirestoreSyncService`: Pushes produce records in strict foreign-key dependency order (merchants -> deliveries -> delivery items -> settlements -> payment installments) in batches of <= 400.
  - `FirestorePullService`: Incremental watermark pulling for deliveries, delivery items, settlements, and installments; full pull for merchants.
  - `firestore.rules`: Subcollection access control for all 5 produce collections under `/households/{householdId}`, enforcing household isolation and financial immutability.
- **Testing & Quality Assurance**:
  - `schema_migration_v3_to_v4_test.dart`: 4 tests verifying fresh v4 initialization, migration from populated v3, foreign key integrity, and rollback.
  - `produce_dao_test.dart`: CRUD, atomic settlement with item linking, payment installments, and household isolation.
  - `produce_sync_test.dart`: 13 tests covering pending counts, batch mark synced, and remote upsert logic.
  - `produce_pdf_test.dart`: 5 tests verifying valid PDF byte generation for all 5 produce reports.
  - Full test suite: **375 / 375 tests passing (0 failures)**.
  - Static analysis: `flutter analyze` reports **0 errors, 0 warnings, 0 infos**.

---

---

## Objective

Build a single Flutter mobile app (Android-first) that digitizes a handwritten agricultural worker accounting notebook. Saves records locally when offline; synchronizes with Firestore when connectivity returns. No paid services permitted.

### Essential Constraints
- Financial accuracy is non-negotiable; no silent data loss or miscalculation.
- App is **not ready for real financial use** until a manual export/import restore has been tested end-to-end.
- Generating a PDF must never settle or modify an account.
- Historical earnings must never be retroactively modified by rate changes.
- No billing account. No Cloud Functions. No Cloud Storage. Free Spark plan only.

---

## Recent Improvements & Fixes (2026-11-11)

### Unicode Devanagari (Nepali) PDF Font Support
- **Problem**: In generated Worker Statement PDFs, any text written in Nepali (Devanagari script) — such as in work entry notes, payment notes, worker names, household names, or void reasons — rendered as unreadable crossed-out missing glyph boxes (`[X][X][X]`).
- **Root Cause**: `package:pdf` previously defaulted to `pw.Font.helvetica()`, which only contains basic ASCII / Latin-1 characters and completely lacks Unicode Devanagari glyphs.
- **Solution**:
  - Bundled offline open-source `NotoSansDevanagari-Regular.ttf` and `NotoSansDevanagari-Bold.ttf` in `assets/fonts/` and declared `- assets/fonts/` in `pubspec.yaml`.
  - Added automatic offline font preloading and fallback handling in `WorkerStatementPdfService`.
  - Merged Noto Sans Devanagari into `pw.ThemeData.withFont(...)` as the base and fallback font across the entire PDF document.
  - Added automated test in `test/features/nepali_pdf_font_test.dart` verifying Nepali notes, work types, worker names, and void reasons render without missing glyphs. All 351 tests pass cleanly.

---

## Recent Improvements & Fixes (2026-11-10)

### 1. Fix Worker Statement PDF Generation Crash on Large Datasets
- **Problem**: Opening Worker Statement for workers with 4–5 months of history (100–200+ days) crashed the app back to the Android home screen.
- **Root Cause**:
  1. `pw.MultiPage` in `package:pdf` has default `maxPages: 20`. Exceeding 20 pages threw unhandled exceptions.
  2. Large monolithic `pw.Table` blocks wrapped inside `pw.Column` prevented page breaking, causing layout budget overflow.
  3. `PdfPreview` default DPI (~400–600 on modern high-density Android displays) rasterized 10+ A4 pages into ~140 MB uncompressed bitmaps per page, exceeding 1.4 GB native heap memory and triggering the Android Low Memory Killer (LMK).
- **Solution**:
  - Chunked tables into 25-row segments in `WorkerStatementPdfService` to allow natural pagination without memory spikes.
  - Set `maxPages: 100` on `pw.MultiPage`.
  - Configured `PdfPreview` in `WorkerStatementPreviewScreen` with `dpi: 110`, `maxPageWidth: 600`, custom loading indicator, and robust error fallback.
  - Verified with 2, 30, 100, and 250+ working days and 60+ payment records in `test/features/pdf_large_dataset_test.dart`.

### 2. Nepali BS Custom Date Range Picker
- **Problem**: "Custom Period" previously used English Gregorian (`showDateRangePicker`) dates.
- **Solution**:
  - Built `showNepaliDateRangePicker()` and `_NepaliDateRangePickerDialog` in `lib/features/shared/widgets/nepali_date_picker.dart` with offline BS month grid, month navigation, Devanagari numerals, two-tap date range selection, and visual range highlighting.
  - Normalized start date to `00:00:00.000` and end date to `23:59:59.999` to ensure queries include every transaction on the boundary dates.
  - Updated `WorkerStatementPreviewScreen` to display BS dates on custom period chips and headers.

### 3. Daily Work-Entry Reminder Notifications
- **Problem**: Parents sometimes forget to enter daily work details for farm workers.
- **Solution**:
  - Implemented `NotificationService` (`lib/core/services/notification_service.dart`) using `flutter_local_notifications: ^22.3.3`, `timezone: ^0.11.2`, and `flutter_timezone: ^5.1.1`.
  - Configured daily zoned notifications at 5:00 PM and 8:00 PM using local timezone (`Asia/Kathmandu`) with high importance channel `hisab_kitab_daily_reminders`.
  - Notification titles: `"Hisab Kitab"`.
    - 5:00 PM message: `"आज काममा आउनुभएका कामदारहरूको विवरण हाल्नुभयो? छुटेको छ भने अहिले नै हाल्नुहोस्।"`
    - 8:00 PM message: `"आजको कामदारहरूको हिसाब-किताब भर्नुभयो त? हाल्न बिर्सनुभएको त छैन?"`
  - Added `RECEIVE_BOOT_COMPLETED`, `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, and `USE_EXACT_ALARM` permissions in `AndroidManifest.xml` alongside `ScheduledNotificationBootReceiver`.
  - Added Settings toggle card with persistent `remindersEnabled` preference in `AppSettingsService` and localized user feedback.
  - Fully offline, requires zero backend or Firebase Cloud Messaging.

---

## Recent Fixes & Progress (2026-11-08)

### Multi-Device WorkEntry & Financial Data Synchronization
- **Problem**: When user logged in across two phones with the same account (`ykarki04@gmail.com`), workers showed up on both phones, but work entries were missing on Phone 1, causing financial totals and worker ledgers to diverge (e.g. Total Owed रु 850 vs रु 0, Total Advance रु 3,000 vs रु 5,000, Saurav Karki ↙ रु 3,000 vs ↙ रु 5,000, He-man Ta ↗ रु 850 vs रु 0).
- **Root Cause**:
  1. `upsertWorkEntryFromRemote` in `sync_dao.dart` performed a strict check `if (!workerExists || !workTypeExists) return;`. Because WorkTypes created on another device had different UUIDs (or weren't yet matched), the check failed and silently returned, discarding the work entry from local SQLite.
  2. Incremental pull watermark (`lastSyncAt`) subsequently advanced, preventing the skipped work entries from ever being fetched on subsequent syncs.
- **Solution**:
  1. **Foreign Key Fallback & Resolution in `SyncDao`**:
     - `upsertWorkEntryFromRemote`: Safely resolves `workTypeId` (matching by ID, by `clientId`, by applicable rate in household, or by active household WorkType, creating a placeholder only if household has no work types). Safely resolves `workerId` (matching by ID, by `clientId`, or inserting placeholder). Financial fields (`earnings_paisa`, `applicable_rate_paisa`, `work_amount`, `work_date`) are strictly preserved and never dropped.
     - `upsertPaymentEntryFromRemote`: Safely resolves `workerId` so payments are never silently discarded.
     - `upsertRateOverrideFromRemote`: Safely resolves `workerId` and `workTypeId`.
  2. **Full Reconciliation Sync (`forceFullPull: true`)**:
     - `FirestorePullService.pullRemoteRecords`: Added `forceFullPull: bool` parameter. When true, clears watermark filter so all historical records are retrieved.
     - `SyncCoordinator.resolveAndSyncForUser`: Triggers full pull reconciliation upon user authentication or app launch.
     - `SyncCoordinator.syncNow`: Defaults to `forceFullPull: true`.
     - `DashboardScreen`, `WorkerListScreen`, `TransactionHistoryScreen`: Added `RefreshIndicator` calling `syncNow(forceFullPull: true)` on swipe-down pull-to-refresh.
  3. **Verification**:
     - 337 / 337 tests passing.
     - Clean `flutter analyze` (0 issues).
     - Fresh release APK built: `build_apks\Hisab-Kitab-release.apk`.

---

## Completed and Verified

- [x] `AGENTS.md` — Persistent agent instructions.
- [x] `README.md` — Project overview.
- [x] `docs/PROJECT.md` — Full product requirements.
- [x] `docs/TECHNICAL.md` — Architecture finalized; free-tier constraints documented; 2 open decisions remain.
- [x] `docs/BRAIN.md` — This file.
- [x] Flutter project initialized — `flutter analyze`: **No issues found**.
- [x] `pubspec.yaml` — All confirmed packages resolved (122 dependencies). `nepali_utils` resolved to v3.0.8 (latest actual).
- [x] `l10n.yaml` + `lib/l10n/app_en.arb` + `lib/l10n/app_ne.arb` — Localization scaffold (English + Nepali).
- [x] `assets/` directory created.
- [x] **Phase 1 Financial Core & Unit Tests** — Exact integer paisa arithmetic, DecimalQuantity, half-up rounding, WorkEntry, PaymentEntry, Worker, WorkType, WorkerRateOverride, WorkerBalance, CalculateEarnings, CalculateWorkerBalance, ResolveApplicableRate. 72 unit tests passing, `flutter analyze`: **No issues found**.
- [x] **Phase 2 Drift Database & Persistence** — 8 Drift tables (`Households`, `Workers`, `WorkTypes`, `WorkerRateOverrides`, `WorkEntries`, `PaymentEntries`, `AuditEvents`, `ExportMetadataEntries`) with `KeyAction.restrict` foreign keys, `PRAGMA foreign_keys = ON;` in `beforeOpen`, `AppDatabase` schema v1 (in-memory + on-disk SQLite), bi-directional entity mappers, 7 atomic DAOs with audit event capture, `WorkerLedgerRepository` using Phase 1 `CalculateWorkerBalance`. 15 data tests passing (87 total tests passing), `flutter analyze`: **No issues found**.
- [x] **Phase 3 State Management & Offline Backup Engine** — Riverpod 2.6 dependency injection (`lib/di/providers.dart`), singleton `AppDatabase` lifecycle management, DAO providers, `WorkerLedgerRepository` provider, reactive stream providers for workers, work types, work entries, and payments, one-shot future providers for balances and transaction history. Offline JSON backup/restore service (`BackupSerializer`, `BackupPayload`) with SHA-256 integrity checksums over canonical payloads, deep structural/enum/foreign key validation, duplicate `client_id` skipping, transactional rollback, and audited restore events. 67 new tests added (154 total tests passing, 0 analyzer issues).
- [x] **Phase 4 Flutter UI and Navigation** — Material 3 mobile-first application shell with responsive layout, agricultural light/dark themes (`AppTheme`), dual AD/BS date formatters (`AppDateFormatter`), full bilingual dictionary (`app_en.arb`, `app_ne.arb`), tabbed shell navigation via `go_router` (`Dashboard`, `Workers`, `Work Types`, `Transactions`, `Settings`), full feature workflows (`AddEditWorkerScreen`, `WorkerDetailsScreen`, `RecordWorkScreen` with live earnings preview, `RecordPaymentScreen` with whole-rupee validation, `TransactionHistoryScreen` with audited voiding, `ManageRateOverridesScreen`, `SettingsScreen` with offline backup/restore flows, and `AuditLogScreen`). 8 comprehensive user journey integration tests (`test/features/ui_workflows_test.dart`) passing (162 total automated tests passing, `flutter analyze`: **No issues found**).
- [x] **Task 5A.1 — Authentication Domain Contracts & Offline Session State** — Immutable `AuthUser` entity (`lib/domain/entities/auth_user.dart`) with `UserRole` enum (`owner`, `member`). Abstract `AuthRepository` interface (`lib/domain/repositories/auth_repository.dart`) with documented invariants: offline-first, total isolation from SQLite/household data, idempotent sign-out. `StubAuthRepository` (`lib/data/auth/stub_auth_repository.dart`) uses a `StreamController`; emits current state immediately on subscription; zero Firebase or SQL coupling. Four Riverpod auth providers added to `lib/di/providers.dart`: `authRepositoryProvider`, `authStateProvider`, `currentUserProvider`, `isAuthenticatedProvider`. Sign-out never mutates `activeHouseholdIdProvider` or any SQLite record. 36 new tests (entity + provider) all passing — **198 total tests passing**, `flutter analyze`: **No issues found**.
- [x] **Task 5A.3 — Authentication UI Screens & Offline Guest Flow** — Implemented `SignInScreen` (`lib/features/auth/screens/sign_in_screen.dart`) and `RegisterScreen` (`lib/features/auth/screens/register_screen.dart`) with form validation, loading states, error presentation banner, Google Sign-In, and prominent "Continue Offline" guest options. Registered `/login` and `/register` in `app_router.dart`. Integrated "Account & Sync Session" card into `SettingsScreen` (`lib/features/settings/screens/settings_screen.dart`) displaying current session status (Guest vs Signed-In email & role) and an audited sign-out confirmation dialog. Guaranteed invariants: guest and sign-out actions never mutate or delete local SQLite records or alter `activeHouseholdIdProvider`. Added English and Nepali ARB translations. Added 6 comprehensive UI/provider tests in `test/features/auth_ui_test.dart`. 204 total tests passing, `flutter analyze`: **No issues found**.
- [x] **Phase 5B — Drift Schema Evolution for Synchronization (Schema v1 → v2)** — Evolved local SQLite schema to v2 in `AppDatabase`:
  - Added timestamp columns (`created_at`, `updated_at`) with `clientDefault` to `Workers`, `WorkTypes`, `WorkerRateOverrides`, `WorkEntries`, `PaymentEntries`, and `Households`.
  - Added `sync_status` to `Households`.
  - Added new synchronization tables: `HouseholdUsers` and `SyncMetadataEntries`.
  - Rebuilt leaf table `worker_rate_overrides` to populate non-null `household_id` from parent worker while preserving all constraints, PKs, FKs, and unique indices.
  - Implemented transactional `migrateV1ToV2` with in-place column additions, deterministic parent backfills, lookup/sync indexes, and in-transaction sentinel validation gate (`updated_at > 0`).
  - Added atomic rollback support: failing migration cleanly leaves `user_version = 1`, preserving all original data and table schemas.
  - Updated DAOs to update `updated_at` and set `sync_status = pending` on record edits and audited voids while keeping historical rate snapshots immutable.
  - Ensured backward-compatible v1 JSON backup export/restore: omitted null fields to preserve original SHA-256 checksums, and resolved `WorkerRateOverride.householdId` order-independently during restore.
  - Verified with 48 automated data and migration tests in `test/data/schema_migration_v1_to_v2_test.dart` and `test/data/backup_serializer_test.dart`. `flutter analyze`: **No issues found**.
- [x] **Stage 5C.1 — Firebase Auth Verification** — Verified `FirebaseAuthRepository` satisfies the offline contract; mapped Firebase Auth exceptions; added test suite covering error codes and AuthException formatting. 220 tests passing.
- [x] **Stage 5C.2 — Household Binding Ceremony & Local UI** — Implemented `HouseholdBindingService` with atomic SQLite transaction linking local households to authenticated accounts via typed 'LINK' confirmation without touching financial records. Added English and Nepali localization strings. 228 tests passing.
- [x] **Stage 5C.3 — Batched Push Synchronization Engine & Firestore Security Rules** — Created production `firestore.rules` (membership, owner-only, financial immutability gates) and `firestore.indexes.json`. Implemented `FirestoreMappers` with server timestamps and integer paisa precision. Implemented `SyncDao` for pending queries and atomic syncStatus transitions. Implemented `DeviceIdService` with persistent device UUID. Implemented `FirestoreSyncService` with dependency ordering (households -> members -> workers/workTypes -> overrides -> entries/payments -> auditEvents), batch chunking (max 400 docs), idempotency via `client_id`, and quota/permission error resilience. Implemented `SyncCoordinator` for connectivity and manual "Sync Now" triggers. Added 13 new unit/integration tests (**241 total tests passing**, `flutter analyze`: **No issues found**).
- [x] **Mobile Testing Fixes (2026-10-16)** — Resolved all issues found during physical Android device testing:
  - **Schema v2 → v3**: Added `address TEXT NULL` to `workers` table. `migrateV2ToV3()` implemented. Entity, mapper, DAO, generated code updated.
  - **Nepali Calendar Picker** (`nepali_date_picker.dart`): Offline BS month grid with Nepali numerals/month names. Defaults to today BS date. AD stored internally.
  - **Android Back Navigation** (`app_scaffold.dart` + `PopScope` on all form screens): Back from tab returns to Dashboard; form screens confirm before discarding unsaved changes.
  - **Automatic Cloud Sync** (`sync_coordinator.dart`, `main.dart`): Auth state listener triggers `autoBindAndSync` on Google/email sign-in and app startup. Offline-safe.
  - **Settings Simplification**: Removed redundant manual "Link Household" card from `settings_screen.dart`.
  - **Backup Serializer**: `address` field in export/restore; default `dbSchemaVersion` updated to 3.
  - **Dashboard Cards**: Cleaner labels distinguishing outstanding payable from advance credits.
  - **Record Payment Screen**: Removed manual payment-type selector; always `PaymentType.payment`. Live before/after balance preview. Nepali date picker.
  - **Worker Details Screen**: Shows address; work history shows actual work type name, quantity, unit, rate, attendance label, notes; full ledger summary.
  - **Add Worker Screen**: Optional address field; removed confusing "owed/advance" fields; signed opening balance; `PopScope` unsaved-data guard.
  - **Lazy Firestore Client**: `_firestore` made lazy to prevent `[core/no-app]` crash in widget tests.
  - **`SyncEngineStatus` safe parse** (`entity_mappers.dart`): `_parseSyncEngineStatus()` falls back to `idle` for unknown legacy DB values (e.g. `"pending"`) instead of throwing `ArgumentError`.
  - **Test suite**: Journey 3 given phone-sized view; `schema_migration_v1_to_v2_test` `schemaVersion` assertions updated 2→3; new `schema_migration_v2_to_v3_test.dart` added.
  - **242 total tests passing. `flutter analyze`: No issues found.**
- [x] **P-10 — Date-wise Work Ledger (2026-10-16)** — Replaced large individual work-entry cards on `WorkerDetailsScreen` with a compact date-wise accounting ledger grouped by Nepali Bikram Sambat year and month, matching a traditional हिसाब-किताब register:
  - Created `lib/features/workers/widgets/worker_work_ledger_view.dart` with `MonthLedgerGroup` data class, `groupEntriesByBsMonth()` static method (using `DateTime.toNepaliDateTime()` extension), `_MonthLedgerCard` (BS month header, monthly total, record count in Nepali numerals), `_CompactLedgerRow` (BS day, work type name, quantity/rate/attendance, earnings, note indicator), `_WorkEntryDetailSheet` bottom sheet (full audit trail + void action).
  - Modified `lib/features/workers/screens/worker_details_screen.dart` — Tab 1 replaced from card list to `WorkerWorkLedgerView`; removed unused `_attendanceLabel` method.
  - Added localization keys (`workTypes`, `monthlyTotal`, `recordsCount`, `daysWorked`, `workRecordDetails`, `task`) to `lib/l10n/app_en.arb` and `lib/l10n/app_ne.arb`; ran `flutter gen-l10n`.
  - 4 new tests in `test/features/worker_work_ledger_test.dart` covering: BS month grouping with correct totals, voided-entry exclusion from active totals, widget renders task name + monthly total + detail sheet, empty state with Record Work CTA.
- [x] **P-11 — Bottom Navigation Improvements (2026-10-16)** — Resolved 5-item congestion on narrow Android screens:
  - Modified `lib/core/theme/app_theme.dart` — both `lightTheme` and `darkTheme` `navigationBarTheme`: height 66, `labelBehavior: alwaysShow`, font size 11, `TextOverflow.ellipsis`, icon size 22.
  - Modified `lib/features/shared/widgets/app_scaffold.dart` — explicit `height: 66`, `labelBehavior: alwaysShow`, changed "Work Types & Rates" label → `workTypes` ("Work Types" EN / "काम प्रकार" NE), added `tooltip` to all destinations.
  - Fixed `lib/features/dashboard/screens/dashboard_screen.dart` — wrapped `recentActivity` `Text` in `Expanded` to prevent `RenderFlex` overflow at 360 px screen width.
  - 3 new tests in `test/features/bottom_navigation_test.dart` covering: 5 labels visible without overflow on 360×640, navigation across all 5 tabs + back returns to Dashboard, Nepali labels visible on narrow screen.
  - **249 total tests passing. `flutter analyze`: No issues found.**


- [x] **Stage 5C.4 — Incremental Pull & Remote Conflict Detection** — Implemented bidirectional pull synchronization with conflict detection:
  - `SyncDao`: Added `get*ByClientId` lookups, pull-side remote merge methods (`upsertWorkerFromRemote`, `upsertWorkTypeFromRemote`, `upsertRateOverrideFromRemote`, `upsertWorkEntryFromRemote`, `upsertPaymentEntryFromRemote`, `upsertAuditEventFromRemote`), and conflict flagging (`markWorkEntryConflict`, `markPaymentEntryConflict`, etc.).
  - Non-negotiable financial immutability: `earnings_paisa`, `applicable_rate_paisa`, `amount_paisa`, and `created_at` are strictly preserved and NEVER overwritten during pull merges.
  - `RemotePullClient` & `FirestoreRemotePullClient`: Abstract client for subcollection fetching with incremental timestamp watermark filtering.
  - `FirestorePullService`: Incremental pull using `SyncMetadata.lastSyncAt` watermark. Detects conflicts when local record has `pending` edits and content differs; writes immutable `SYNC_CONFLICT` `AuditEvent`; never silently overwrites or auto-resolves.
  - Conflicted records excluded from balance calculation; `WorkerDetailsScreen` and `BalanceBadge` present a prominent warning banner when `hasPendingConflicts` is true.
  - Wired into `SyncCoordinator` (push then pull on connectivity and "Sync Now") and Riverpod DI (`remotePullClientProvider`, `firestorePullServiceProvider`).
  - Added bilingual localization keys for conflict warnings.
  - 10 comprehensive integration tests in `test/data/firestore_pull_service_test.dart` covering deduplication, conflict detection, content equality, financial immutability, balance exclusion, audit deduplication, watermark updates, and quota resilience.
  - **259 total tests passing. `dart analyze`: No issues found.**

- [x] **Stage 5C.6 & 5C.7 — Safe Conflict Resolution & Same-Account Multi-Device Recovery (2026-10-18)**:
  - **Product Scope Decision**: The owner and mother use the **SAME Google account** across phones. Single household and shared dataset. Separate user accounts, member invitations, invitation codes, member management, and revocation workflows are removed from scope.
  - **Local-First Isolation Safeguard**: Authentication alone never automatically claims, uploads, or overwrites local SQLite data. Default offline household remains intact until explicit user action.
  - **Cloud Discovery & Initial Recovery (`CloudHouseholdRecoveryService`)**:
    - Discovers cloud households owned by the signed-in Google account (`findHouseholdsForOwner`).
    - Full sequential restore across foreign-key dependency tree (`households` -> `household_users` -> `workers` -> `work_types` -> `worker_rate_overrides` -> `work_entries` -> `payment_entries` -> `audit_events`).
    - All recovered rows marked `syncStatus = synced`; local device watermark initialized; audited `CLOUD_RECOVERY` event recorded.
    - Idempotent and safe against duplication via `insertOnConflictUpdate`.
  - **Safe Manual Conflict Resolution (`ConflictResolutionService` & `SyncDao`)**:
    - Full side-by-side comparison screen (`ConflictResolutionScreen` at `/conflicts`): "This Phone" vs "Cloud / Other Phone".
    - Explicit user choice: "Keep This Phone's Version" vs "Apply Cloud Version" with confirmation dialogs.
    - Non-negotiable financial immutability: `earnings_paisa`, `applicable_rate_paisa`, `amount_paisa`, and `created_at` are strictly preserved even when remote lifecycle updates (void/active) are applied.
    - Atomic transaction logs `AuditEvent(action: correct)` and sets `syncStatus = pending` to propagate across devices.
    - Unresolved conflicts exclude records from worker balances and flag `hasPendingConflicts`; resolution immediately restores certainty and recalculates ledger balance.
  - **Settings UI Enhancements (`SettingsScreen`)**:
    - Shows cloud household discovery banner with "Connect & Download Data" for second phone.
    - Shows explicit "Link to My Account" card for initial offline household.
    - Displays prominent conflict review warning banner linking directly to `/conflicts`.
- [x] **Worker Statement PDF Generation & Export (2026-10-18)**:
  - **Service (`WorkerStatementPdfService`)**:
    - Created `lib/features/reports/services/worker_statement_pdf_service.dart`.
    - Generates professional, multi-page A4 PDF worker statements completely offline using built-in standard fonts.
    - Includes farm header, household ID, worker details (name, phone, client ID), generation date (AD and Bikram Sambat BS), statement period scope, and an explicit informational read-only notice banner.
    - Prominent conflict warning banner appears if the worker has any pending cross-device conflicts.
    - Financial summary cards show Opening Balance, Total Active Earnings, Total Active Payments, and Net Closing Balance clearly classified as "OWED TO WORKER" (positive), "ADVANCE PAID / WORKER EXCESS" (negative), or "ACCOUNT SETTLED" (zero).
    - Detailed work entries table: AD & BS dates, work type name, attendance type, quantity & unit, applicable rate, and earnings. Voided records are explicitly labelled and excluded from active earnings sum.
    - Detailed payment entries table: AD & BS dates, payment mode, amount, and voided status notes.
    - Formal signature section for worker and farm administrator.
    - Strict read-only guarantee: produces 0 SQLite mutations and never alters account or transaction status.
  - **Preview & Sharing Screen (`WorkerStatementPreviewScreen`)**:
    - Interactive PDF preview via `pdf` and `printing` packages at `/workers/:id/statement`.
    - Filter chips: "All Time", "This Month (BS)", and "Custom Period" (BS date picker).
    - Native print, PDF file sharing, and save actions.
  - **Navigation & Integration**:
    - Accessible directly from `WorkerDetailsScreen` (top AppBar icon action and dedicated OutlinedButton).
    - Added English and Nepali localization strings.
  - **Verification**:
    - 5 automated tests in `test/features/worker_statement_pdf_test.dart` verifying layout generation, %PDF magic header, status classification, conflict warning display, and zero database mutations.
    - **279 total tests passing. `flutter analyze`: No issues found.**
- [x] **Branded Loading & Splash Experience (2026-10-18)**:
  - **Native Android Splash Screen**:
    - Created `@color/splash_bg` in `android/app/src/main/res/values/colors.xml` (`#1E6F43` agricultural green) and `values-night/colors.xml` (`#0D2B1B` deep forest green).
    - Updated `launch_background.xml` (standard & v21) to center the app launcher icon against `@color/splash_bg`, eliminating white/black startup flashes.
  - **Custom Vector Branded Logo (`BrandedLogo`)**:
    - Built with Flutter `CustomPainter` (`lib/features/shared/widgets/branded_logo.dart`): traditional farm ledger book with ruled accounting lines, golden bookmark ribbon, animated gently-swaying green agricultural sprout, and a golden Nepali Rupee coin stamped with authentic `रू` currency symbol and gleam shimmer.
    - Full light/dark mode adaptation.
    - Respects accessibility `disableAnimations` / `MediaQuery.disableAnimationsOf(context)` and test environments to disable infinite loops.
  - **Branded Startup Screen (`BrandedLoadingScreen`)**:
    - Created in `lib/features/shared/widgets/branded_loading_screen.dart`.
    - Features `BrandedLogo`, app title "Digital Khetala Hisab-Kitab", localized tagline ("अफलाइन कृषि हिसाब-किताब" / "Offline Agricultural Accounting"), and smooth capsule progress bar.
    - Rendered in `main.dart` via `MaterialApp.router` `builder` while SQLite database initialization is in flight — zero arbitrary delay, transitions the moment DB is ready.
    - Used in `DashboardScreen` during initial household load.
  - **Consistent In-App Loading & Duplicate Protection**:
    - Standardized `LoadingView` (`lib/features/shared/widgets/loading_error_views.dart`) with theme green indicator and localized loading message.
    - Added `_isSyncing` guard and in-button spinner on `SettingsScreen` cloud recovery to prevent duplicate concurrent submissions.
  - **Lightweight Architecture**: 100% Flutter Canvas vector rendering with 0 heavy GIFs, videos, or additional packages.
  - **Verification**:
    - 9 comprehensive unit and widget tests in `test/features/branded_loading_test.dart` covering painter, reduced-motion, EN/NE localization, dark theme, and startup transitions.
    - **288 total tests passing. `flutter analyze`: No issues found.**

---

## Current Stage

**Branded launch and loading experience complete. All core features (financial engine, offline persistence, same-account cloud sync, conflict resolution, cloud recovery, date-wise ledger, PDF statements, branded splash/loading) verified across 288 automated tests with 0 analyzer issues.**

**APK build complete:**
- Optimized Release APK: `build_apks/Digital-Khetala-Hisab-Kitab-release.apk` (64.2 MB)
- Debug APK: `build_apks/Digital-Khetala-Hisab-Kitab-debug.apk` (191.6 MB)

**Next: Conduct physical Android device testing (export/restore, Google sign-in sync, and PDF sharing).**

---

## Confirmed Decisions

| Decision | Value |
|---|---|
| Target platform | Android (Flutter), iOS later |
| Flutter SDK | 3.38.7 / Dart 3.10.7 |
| Multi-device Model | Single shared Google account across household devices (no invitations or separate member management) |
| Authentication | Google Sign-In + Email/Password via Firebase Auth (free Spark plan) |
| Backend sync | Firebase Firestore (free Spark plan) — sync endpoint only |
| Backup method | Manual user-initiated export to JSON file — no Cloud Functions |
| Backup storage | User-managed (Google Drive, email, USB) |
| Local persistence | `drift` (SQLite ORM) — primary data store; fully offline |
| State management | Riverpod 2.6.1 with `riverpod_generator` |
| Routing | `go_router` |
| Sync architecture | SQLite-primary; Firestore is sync endpoint; `client_id` idempotency |
| Conflict handling | Flag as `conflict`; side-by-side review UI; never auto-resolve; excluded from balance until resolved |
| Balance formula | `opening_balance + SUM(ACTIVE earnings) − SUM(ACTIVE payments)` — always from ledger |
| Currency | NPR |
| Monetary storage | Integer paisa (1 NPR = 100 paisa) |
| Input — payments/manual | Whole rupees; stored as `rupees × 100` paisa |
| Input — calculated earnings | `round_half_up(work_amount × rate_paisa)`; displayed to nearest paisa |
| Rate capture | `WorkEntry.applicable_rate` written once at creation; immutable |
| Earnings storage | `WorkEntry.earnings` computed and stored at creation; never recomputed |
| Partial-day entry | User enters raw amount; optional calculate button; no auto-fraction |
| Correction model | Audited voids/reversals; `status` field; AuditEvent with before/after snapshots |
| PDF generation | Read-only; on-device; never triggers any write or settlement |
- [x] **Final Mobile Testing Fixes & Production Polish (2026-10-19)**:
  - **App Launch Experience**: Branded launch screen displays on every app startup (~1s) using `appStartupProvider` and `splashDurationProvider` (0ms in test environments). Configured native Android 12+ splash attributes (`values-v31/styles.xml` and `values-night-v31/styles.xml`) referencing `@color/splash_bg` and `@drawable/launch_background`.
  - **Worker Work-History Balances**: Corrected running balances across worker profiles, ledger views, and transaction history. Implemented `calculateLedgerRunningBalances(...)` in `WorkerLedgerRepository` (sorting stably by date, creation timestamp, and entry type). Added `runningBalance` to `LedgerTransactionItem`, `WorkLedgerItem`, and `PaymentLedgerItem`. Updated `WorkerDetailsScreen` and `WorkerWorkLedgerView` (`_CompactLedgerRow`, `_WorkEntryDetailSheet`) to display exact running balance after each entry. Updated `TransactionHistoryScreen` to display running balance per tile. Added provider invalidation on all work, payment, and void operations. Added automated regression suite in `test/features/worker_running_balance_test.dart`.
  - **Automatic Cloud Linking & Sync**: Full offline capability preserved. On user sign-in (Google/Email), `SyncCoordinator.autoBindAndSync` automatically binds local households or discovers and restores existing remote households for multi-device setups via `CloudHouseholdRecoveryService`. Removed manual "Link Household to Cloud" card from `SettingsScreen`.
  - **Audit Trail Log Clean-up**: Removed developer/diagnostic "Audit Trail Log" from normal user `SettingsScreen` while strictly preserving internal `audit_events` tables, `AuditEventDao`, and transaction logging integrity.
  - **Branded App Icon**: Replaced default Flutter branding with custom agricultural ledger logo (ledger book + golden NPR रू coin + sprout) across mipmap densities (`mdpi`, `hdpi`, `xhdpi`, `xxhdpi`, `xxxhdpi`), adaptive icon XMLs (`anydpi-v26/ic_launcher.xml`, `ic_launcher_round.xml`), and 512x512 store asset (`assets/app_logo.png`).
  - **App Name**: Set Android launcher name and app metadata to **Hisab Kitab** (`android:label="Hisab Kitab"` in `AndroidManifest.xml`).
  - **Verification**: 292 / 292 tests passed. `flutter analyze`: **0 issues found**. Release APK built: `build\app\outputs\flutter-apk\app-release.apk` (64.4MB).

- [x] **Global Developer Admin Architecture (2026-10-25)**:
  - Corrected requirement from single-household owner panel to **Global Developer Admin Back-Office**.
  - `firestore.rules`: Added `isDeveloperAdmin()` allowlist checking developer UID (`Xift2zcr5WaErySDWGpMMrmgqq73`) and verified email (`sauravkarki279@gmail.com`). Permitted collection `list` on `/households` and `read` on all subcollections strictly for developer. Zero write permissions granted to developer (strict read-only enforcement in Phase 1).
  - Ordinary users remain 100% isolated to their own household via `isMember(householdId)` and `owner_uid` filters.
  - `admin-panel/`: Refactored to multi-tenant back-office. Added **Household Directory View** (`household-directory-view.js`) and topbar **Household Selector Dropdown**. Replaced `requireOwner()` with `requireDeveloperAdmin()`.
  - Added `loadAllHouseholds()` in `js/firestore.js`. All sub-views dynamically inspect the selected active household.
  - Zero Flutter source code (`lib/*`), schemas, or `pubspec.yaml` modified.

- [x] **Critical Bug Fixes — Google Auth, Firestore Batch Rules, Multi-Account Isolation (2026-10-30)**:

  **Issue A — Google Sign-In on Android (SHA fingerprints):**
  - Root cause: `android/app/google-services.json` had `"oauth_client": []` — no SHA certificates registered.
  - Fix: Registered SHA-1 (`C7:F5:D5:...`) and SHA-256 (`1A:36:F9:...`) via Firebase Management API. Downloaded updated `google-services.json` (now includes `oauth_client` type 1 with correct `client_id`).
  - Added `PlatformException` catch block in `lib/data/auth/firebase_auth_repository.dart` with specific handling for codes `sign_in_canceled`/`12501`, `network_error`/`7`, and `10`/`12500` (configuration error with friendly advice).
  - **Impact:** Google Sign-In should now work on Android devices that were failing silently.

  **Issue B — Firestore Batch 403 PERMISSION_DENIED on initial sync:**
  - Root cause: `isMember()` used `exists()` which only sees documents committed BEFORE the batch. Initial sync batch creates `households/{id}` + `members/{uid}` atomically, so `exists(memberDoc)` returns false during the same batch.
  - Fix: `isMember()` and `isOwner()` now also check `existsAfter()` / `getAfter()` plus direct `owner_uid` comparison on the household document. This allows initial household creation batch to succeed.
  - `firestore.rules` **deployed** — confirmed `+  firestore: released rules firestore.rules to cloud.firestore`.

  **Issue C — Multi-Account Local Data Contamination:**
  - Root cause 1: `kDefaultHouseholdId = 'default-household-01'` hardcoded — all devices share the same offline household ID.
  - Root cause 2: `autoBindAndSync()` never handled the case where the local household was already bound to a different user.
  - Root cause 3: `_signOut()` did not reset `activeHouseholdIdProvider` or invalidate Riverpod providers — stale data remained visible.
  - Fix: Added `resolveAndSyncForUser()` to `SyncCoordinator` with 4-step resolution:
    1. Check if user already has their own local household in SQLite.
    2. Check Firestore for existing cloud household owned by this user.
    3. If neither exists but an unlinked offline household is present, bind it to this user.
    4. Otherwise create a fresh UUID-based household scoped to this user only.
  - Updated `lib/main.dart` auth state listener to call `resolveAndSyncForUser()`.
  - Updated `_signOut()` in `settings_screen.dart` to invalidate all household/data providers and reset `activeHouseholdIdProvider`.
  - Added `getHouseholdsByOwnerUserId()` and `getUnlinkedOfflineHousehold()` methods to `HouseholdDao`.
  - 3 new isolation test scenarios in `test/domain/household_resolution_and_isolation_test.dart` — all passing.

  **Admin Panel Redeploy:**
  - The live site `https://khetala-hisab-kitab.web.app` was serving the OLD "household owner" code.
  - Admin panel `admin-panel/` (global developer back-office code) **deployed** to Firebase Hosting.
  - **Impact:** Admin panel now shows "Global Developer Admin" UI instead of "Access Denied — household owner" message.

  **Test results after all fixes:**
  - **295 / 295 tests passing** (292 existing + 3 new isolation tests).
  - `flutter analyze`: **No issues found**.
  - New release APK built: `build_apks\Digital-Khetala-Hisab-Kitab-release.apk` (64.5 MB).

- [x] **Critical Bug Investigation & Fix — Multi-Device Cloud Synchronization (2026-11-03)**:
  - **Problem Reported:** Phone A logged in with Gmail and created workers. Phone B logged into the same Gmail account, but no workers appeared (empty worker list). New workers created on Phone B also failed to appear on Phone A.
  - **Root Cause 1 (BUG-8 - Critical):** In `SyncCoordinator._resolveAndSyncForUserInternal()`, `discoverCloudHouseholds()` and `restoreHouseholdFromCloud()` were wrapped in the *same* try-catch block. If cloud discovery succeeded but restore threw an exception (e.g. index/network/initial sync hiccup), the exception was silently caught and execution fell through to Step 3 — creating or binding a fresh offline household on Phone B rather than waiting or retrying the cloud restore. Phone B thus operated in a separate empty household context.
    - *Fix:* Separated discovery try-catch from restore execution. Restore errors now propagate without silently degrading into local household creation.
  - **Root Cause 2 (BUG-10 - High):** `Worker` schema v3 added the `address` field, but `FirestoreMappers.workerToFirestore()` omitted `'address': worker.address` and `FirestoreMappers.workerFromFirestore()` omitted `address: data['address'] as String?`. Worker addresses were never uploaded or restored from cloud.
    - *Fix:* Added `address` field to both directions in `FirestoreMappers`.
  - **Root Cause 3 (BUG-MERGE - High):** In `SyncDao.upsertWorkerFromRemote()`, the local SQLite merge path omitted `address: remote.address`. Even if remote records were fetched, existing local rows never updated their addresses.
    - *Fix:* Added `address: Value(remote.address)` to the merge companion in `SyncDao`.
  - **Root Cause 4 (BUG-2 - Medium):** In `SyncCoordinator._selectPrimaryHousehold()`, a hardcoded `if (h.id == 'default-household-01') return h;` check bypassed normal `createdAt` sorting. If both a legacy placeholder and a real UUID household existed in Firestore, the wrong one could be selected.
    - *Fix:* Removed the hardcoded ID check; `_selectPrimaryHousehold` now consistently selects the earliest-created household (`createdAt` order).
  - **Root Cause 5 (BUG-ADDR-CONFLICT - Medium):** In `FirestorePullService`, the conflict equality check for workers omitted `local.address == remote.address`. An address-only change made remotely on a pending local record would not trigger a conflict and would be silently skipped.
    - *Fix:* Added address equality check and included address in both local and remote audit snapshot metadata.
  - **Firestore Index Deployed:** Added composite index for `households` collection on `owner_uid ASC, created_at ASC` to `firestore.indexes.json` and deployed via Firebase CLI (`+ firestore: deployed indexes in firestore.indexes.json successfully`).
  - **Test Suite Modernization:** Fixed `appStartupProvider` so it does not overwrite `localeProvider` or hang in test environments; added 17 new regression tests in `test/data/multi_device_sync_regression_test.dart`.
  - **Results:**
    - **319 / 319 automated tests passing** (0 failures).
    - `flutter analyze`: **No issues found** (0 warnings, 0 errors, 0 infos).
    - New release APK built: `build_apks\Digital-Khetala-Hisab-Kitab-release.apk` (64.5 MB).

- [x] **Secure Worker Deletion & Work Entry Deletion Implementation (2026-11-04)**:
  - **Worker Archival:** Added `archiveWorkerWithAudit` to `WorkerDao`. Sets `isActive = false`, records `AuditEvent` with `action: AuditAction.archiveAction`, preserves all historical balances, payments, work records, and overrides.
  - **Worker Restoration:** Added `restoreWorkerWithAudit` to `WorkerDao`. Sets `isActive = true`, records `restoreAction`, restores worker to active lists.
  - **Financial History Protection:** Added `WorkerFinancialSummary` to `WorkerDao`. Permanently deleting a worker is strictly BLOCKED if they have any work entries, payments, rate overrides, non-zero opening balance, or non-zero net balance. UI presents a clear explanation and offers "Archive Worker Instead".
  - **Account-Owner Verification:** Permanent deletion of clean workers (0 records) requires explicit account-owner re-authentication via `AuthRepository`:
    - Google accounts: prompts Google Sign-In re-authentication (`reauthenticateWithGoogle`).
    - Password accounts: prompts for account password (`reauthenticateWithPassword`).
    - Offline/stub mode: prompts user to type 'DELETE' in confirmation text box.
  - **Work Entry Deletion:** Implemented `DeleteWorkEntryDialog` showing worker name, dual BS/AD date, task, quantity/rate, total earnings, and warning. Voids entry with `status: voided`, records `voidReason: 'Deleted by user'` and an audited void event, and recalculates earnings and net balance immediately.
  - **Sync Tombstone Propagation:** `FirestoreSyncService` pushes tombstones (`is_deleted: true, is_active: false`) for permanently deleted workers. `FirestorePullService` applies tombstones and deletes clean local rows without re-inserting them, ensuring deleted records never reappear upon sync.
  - **UI Integration:** Updated `WorkerListScreen` with Active/Archived segmented filter chips; updated `WorkerDetailsScreen` with Archived banner, Restore action, and AppBar action menu (Archive, Restore, Permanent Delete); updated `worker_work_ledger_view.dart` and `transaction_history_screen.dart` with Delete Work Entry actions.
  - **Testing & Quality:** Added 14 new automated tests across `test/domain/worker_lifecycle_test.dart`, `test/features/work_entry_deletion_test.dart`, and `test/data/reauth_and_deletion_sync_test.dart`.
  - **Results:**
    - **333 / 333 tests passing** (0 failures).
    - `flutter analyze`: **No issues found** (0 warnings, 0 errors).



---

## Technical Decisions (Confirmed & In-Place)

| Area | Decision |
|---|---|
| Money representation | Integer paisa (`inPaisa`), `Money` value object, half-up rounding |
| Local database | Drift (SQLite) with foreign keys enabled (`PRAGMA foreign_keys = ON;`) |
| State management | Riverpod 2.6 (providers in `lib/di/providers.dart`) |
| Navigation | GoRouter (`app_router.dart`) with bottom navigation bar |
| Localization | English + Nepali (ARB files, Flutter gen-l10n) |
| Date storage | ISO 8601 (AD) internally; BS display via `nepali_utils` v3.0.8 |
| Authorization | Firestore security rules; client UI guards are UX only |
| App Launcher Name | **Hisab Kitab** |

---

## Documented Free-Tier Limitations

| Limitation | Impact | Mitigation |
|---|---|---|
| No automated backups | Backup only happens when user exports | App warns if no export in 7 days |
| Phone loss before last export | Local-only records since last export are lost | Firestore sync preserves synced records |
| Firestore quota exceeded | Sync may fail on busy days | Records stay local; retry next day; user notified |
| Import does not roll back Firestore | Restore merges, does not overwrite | Void unwanted records manually via audit trail |

---

## Unresolved Decisions Requiring Input

| # | Question | Impact |
|---|---|---|
| 7 | **Partial-day pre-fill**: should PARTIAL_DAY pre-fill `work_amount` with a fraction? | Work entry UX only |

---

## Known Risks

| Risk | Status |
|---|---|
| No automated backup | Documented limitation — manual export + 7-day warning |
| Phone loss before export | Documented limitation — Firestore sync is partial mitigation |
| Firestore quota exceeded | Mitigated — graceful failure, local queue, retry |
| Import restore not yet tested | **Open** — hard production gate |
| Floating-point monetary errors | Resolved — paisa integers |
| Sync duplicates | Resolved — client_id idempotency |
| Silent conflict overwrite | Resolved — conflict flag + manual resolution UI |
| Rate history mutation | Resolved — applicable_rate immutable |
| `nepali_utils` v3.0.8 adequacy | Resolved — BS calendar verified working on device |
| `SyncEngineStatus` enum staleness | Resolved — safe parse helper with `idle` fallback |
| Work history balance drift | Resolved — derived chronological running balances + regression suite |

---

## Next Steps (In Order)

1. [x] Write unit tests for the balance formula and monetary arithmetic — **Complete (72 tests)**.
2. [x] Create the `drift` `AppDatabase` with all tables and schema v1 — **Complete**.
3. [x] Write each DAO and integration-test with in-memory + on-disk SQLite — **Complete**.
4. [x] Implement manual backup/restore service — **Complete**.
5. [x] Set up Riverpod state management providers — **Complete (154 total tests)**.
6. [x] Build all mobile UI screens — **Complete (162 total tests)**.
7. [x] Firebase Auth + Firestore synchronization engine (Stage 5C.3) — **Complete (241 tests)**.
8. [x] Mobile testing fixes — **Complete (242 tests, 0 analyzer issues)**.
9. [x] P-10 Date-wise Work Ledger — **Complete (249 tests)**.
10. [x] P-11 Bottom Navigation Improvements — **Complete (249 tests, 0 analyzer issues)**.
11. [x] Stage 5C.4 — Incremental Pull & Remote Conflict Detection — **Complete (259 tests, 0 analyzer issues)**.
12. [x] Stage 5C.6 & 5C.7 — Safe Conflict Resolution & Same-Account Cloud Recovery — **Complete (274 tests, 0 analyzer issues)**.
13. [x] PDF statement generation & export (read-only, on-device, no ledger mutation) — **Complete (279 tests)**.
14. [x] Branded loading experience & native splash screen — **Complete (288 tests, 0 analyzer issues)**.
15. [x] Final Mobile Testing Fixes & Production Polish — **Complete (292 tests, 0 analyzer issues, release APK built)**.
16. [x] **Critical Bug Fixes — Google Auth, Admin Panel, Multi-Account Isolation (2026-10-30)**.
17. [x] **Multi-Device Cloud Synchronization Bug Fixes & Regression Suite (2026-11-03)** — **Complete (319 tests passing, 0 analyzer issues, release APK built, Firestore indexes deployed)**.
18. [x] **Secure Worker Deletion & Work Entry Deletion (2026-11-04)** — **Complete (333 tests passing, 0 analyzer issues)**.
19. [x] **Branded App Icon & Android Launcher Integration (2026-11-04)** — **Complete (Master 1024x1024, legacy square/round, and API 26+ adaptive icons across all mdpi to xxxhdpi densities, release APK built)**.
20. [x] **Multi-Device WorkType Seed Canonical Alignment & Foreign Key Integrity Fix (2026-11-06)** — **Complete (Deterministic seed IDs, canonical WorkType re-pointing, FK parent guards in SyncDao, full pull for FK parents in FirestorePullService, 336/336 tests passing, 0 analyzer issues, Release APK built)**.
21. [x] **Worker Statement PDF Crash Fix, Nepali BS Custom Date Picker & Twice-Daily Local Reminders (2026-11-10)** — **Complete (Chunked PDF tables + maxPages 100 + DPI 110 fix, BS date range picker dialog, local notifications at 5 PM & 8 PM, 350/350 tests passing, 0 analyzer issues)**.
22. **[Next - User Action]** Install updated app on mobile devices and verify daily notifications and large PDF generation on physical device.
23. **[Before real financial use]** Complete physical device end-to-end audit (data integrity & offline recovery).




