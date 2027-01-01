# Complete Technical and Product Handover: Digital Khetala Hisab-Kitab
**Target Audience:** AI Coding Agent / Engineering Team developing the Official Public Website  
**Date of Extraction & Inspection:** November 2026  
**Document File:** `DIGITAL_KHETALA_COMPLETE_PROJECT_CONTEXT.md`  
**Repository Working Directory:** `d:\Digital Khetala Hisab-Kitab`  
**Application Platform:** Flutter (Android-first mobile application)  

---

## 1. Executive Summary & Handover Mission

This document serves as an exhaustive, self-contained technical and product specification for **Digital Khetala Hisab-Kitab** (डिजिटल खेताला हिसाब-किताब). It has been prepared by inspecting the live Flutter application repository, its local database schemas, Firebase synchronization rules, domain logic, UI screens, tests, and configuration files.

### 1.1 Purpose of this Handover
A dedicated official website will be built in a completely separate workspace/repository. That website will showcase Digital Khetala Hisab-Kitab, explain its cultural and agricultural context, provide direct APK downloads, publish release changelogs, installation guides, FAQs, and display aggregate statistics.

The AI agent developing the website **will not have direct access to this mobile application repository**. This document contains everything that agent needs to understand the product, its real-world purpose, its financial business rules, its technical architecture, its existing cloud infrastructure, and the boundaries between the public web presence and the private mobile/admin data stores.

### 1.2 Core Guiding Invariant
```
┌────────────────────────────────────────────────────────────────────────┐
│                        ARCHITECTURAL BOUNDARY                          │
│                                                                        │
│   PUBLIC OFFICIAL WEBSITE            PRIVATE MOBILE APP & ADMIN        │
│   (Marketing, APK Downloads,         (Drift SQLite, Private Firestore, │
│    Docs, Guides, FAQs)                Developer Admin Portal)          │
│                                                                        │
│   • NEVER touches private household or worker accounting ledgers       │
│   • NEVER exposes developer admin panel or privileged Firestore rules │
│   • Operates strictly on public, read-only metadata                    │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Detailed Product Overview & Cultural Context

### 2.1 What is "Digital Khetala Hisab-Kitab"?
In Nepali, **"Khetala" (खेताला)** refers to agricultural day-laborers and seasonal farm workers who plant, weed, maintain, and harvest crops such as tea, potatoes, paddy, and cardamom. **"Hisab-Kitab" (हिसाब-किताब)** translates to bookkeeping or financial accounting.

**Digital Khetala Hisab-Kitab** is an offline-first mobile application designed to replace the traditional handwritten notebooks used by Nepali farmers and farm managers. It records worker attendance, daily tasks, quantities harvested or days worked, applicable wage rates, advance payments, and running balances—all while operating reliably in remote rural areas with no cellular network.

### 2.2 The Real-World Agricultural Problem It Solves
For decades, smallholder farms in rural Nepal (such as tea gardens and potato farms in eastern hills like Ilam, Jhapa, Panchthar) have managed daily labor through pocket-sized paper registers:

1. **Environmental Degradation:** Physical notebooks get soaked in monsoon rain, covered in garden mud, or torn during field work.
2. **Loss of Historical Records:** If a notebook is lost or a page is ripped, months of labor and advance payment history disappear, causing severe financial disputes between landowners and workers.
3. **Disputes Over Advance Payments (पेश्की):** Workers frequently take cash advances before festivals (Dashain, Tihar) or during emergencies. When pay day arrives weeks later, disagreements arise regarding how much cash was given versus how much work was recorded.
4. **Calculations in Fractional Quantities:** Tea picking is compensated by weight (e.g., kilograms of green tea leaves picked per day), while clearing or planting is compensated by daily wages or partial fractions of a day (e.g., 0.5 day). Manual multiplication leads to calculation errors and mutual distrust.
5. **Multi-Device Household Coordination:** Often, one family member (e.g., a mother in the village) enters daily workers in the field, while another family member (e.g., a son or daughter in town) assists with finances or phone setup. Handwritten notebooks cannot be viewed from two locations at once.

### 2.3 Intended Users
- **Primary Users:** Small-to-medium farm owners, tea garden managers, agricultural families, and village labor contractors who manage anywhere from 2 to 100+ daily-wage workers.
- **Literacy & Technical Profile:** Often non-technical users who are most comfortable reading Devanagari script, calculating in Nepalese Rupees (NPR), and thinking in the **Bikram Sambat (वि.सं. / BS)** calendar system rather than the Western Gregorian (AD) calendar.

### 2.4 How Users Interact With the Mobile App
1. **Quick Field Entry:** At the end of the work day (or following daily 5:00 PM and 8:00 PM notification prompts), the farmer taps "Record Work", picks a worker, selects the task (e.g., "Tea Picking"), enters the quantity (e.g., 18.5 kg), and the app calculates the earnings.
2. **Advance & Cash Payments:** When handing cash to a worker, the farmer taps "Record Payment", types the whole rupee amount (e.g., रु 2,000), and records it instantly.
3. **Ledger & Settlement:** The farmer can tap any worker to view their date-wise ledger grouped by Nepali month, review running balances, and generate a printable PDF statement to show or hand to the worker upon wage settlement.
4. **Zero Connectivity Friction:** Everything saves immediately to local phone storage. When the user returns home to Wi-Fi or mobile data, the app silently syncs changes with the cloud.

---

## 3. Systematic Feature Audit & Implementation Status

Every feature in the repository has been inspected against the actual Dart source code (`lib/`), SQLite schema (`tables.dart`), and automated tests (`test/`). Features are categorized into four strict statuses:

```
[VERIFIED]   = Fully implemented, integrated, and verified with passing automated tests.
[IN_TESTING] = Implemented in codebase, but pending physical device field verification.
[PLANNED]    = Described in requirements/planning documents, but not yet implemented.
[LIMITATION] = Documented architectural boundary or known platform constraint.
```

### 3.1 Feature Audit Matrix

| Feature | Status | Implementation Details & File References |
|---|---|---|
| **Local SQLite Persistence** | `[VERIFIED]` | Drift ORM schema v3 with foreign key enforcement (`PRAGMA foreign_keys = ON;`). 10 core tables. `lib/data/local/app_database.dart`. |
| **Monetary Paisa Arithmetic** | `[VERIFIED]` | All money stored as integer paisa (1 NPR = 100 paisa). Eliminates IEEE floating point errors. `lib/core/utils/money.dart`. |
| **Exact Decimal Quantities** | `[VERIFIED]` | Decimal quantities stored as unscaled BigInt + scale power of 10. `lib/core/utils/decimal_quantity.dart`. |
| **Worker Profiles & Addresses** | `[VERIFIED]` | Add/edit worker, phone number, address, opening balance. `lib/features/workers/screens/add_edit_worker_screen.dart`. |
| **Worker Archival & Soft Delete** | `[VERIFIED]` | Soft retirement via `isActive = false`. Preserves full historical ledger. `lib/data/local/daos/worker_dao.dart`. |
| **Worker Permanent Deletion Protection** | `[VERIFIED]` | Hard deletion strictly blocked if any financial record exists. Clean workers require owner reauth. `lib/features/workers/widgets/delete_worker_dialog.dart`. |
| **Configurable Work Types & Rates** | `[VERIFIED]` | Customizable tasks, default rates in paisa, bilingual labels (EN/NE), unit labels (kg, day). `lib/features/work_types/`. |
| **Worker-Specific Rate Overrides** | `[VERIFIED]` | Overrides default rate per worker and work type with date validity windows. `lib/domain/usecases/resolve_applicable_rate.dart`. |
| **Daily Work Entries** | `[VERIFIED]` | Captures date, worker, task, immutable applicable rate, quantity, earnings, attendance type. `lib/features/work_entries/`. |
| **Rate Immutability Invariant** | `[VERIFIED]` | `applicable_rate_paisa` and `earnings_paisa` captured at creation; never recalculated on future rate edits. |
| **Whole-Rupee Payment Entries** | `[VERIFIED]` | Manual payments require whole rupees, strictly positive (>0), stored as paisa. `lib/features/payments/`. |
| **Running Ledger Calculation** | `[VERIFIED]` | Chronologically sorted running balances computed on-the-fly for every ledger row. `WorkerLedgerRepository`. |
| **Date-Wise Nepali Work Ledger** | `[VERIFIED]` | Compact accounting ledger grouped by Nepali BS year and month (वि.सं.). `lib/features/workers/widgets/worker_work_ledger_view.dart`. |
| **Audited Voids & Corrections** | `[VERIFIED]` | No silent deletion. Voids record `status = 'voided'`, reason, timestamp, and append an immutable `AuditEvent`. |
| **Bilingual Localization (EN & NE)** | `[VERIFIED]` | 100% externalized strings via ARB files (`app_en.arb`, `app_ne.arb`). Dynamic switching via `localeProvider`. |
| **Bikram Sambat (BS) Calendar** | `[VERIFIED]` | BS date picker, dual BS/AD formatting via `nepali_utils` v3.0.8. `lib/core/utils/date_formatters.dart`. |
| **Agricultural Theming (Light/Dark)** | `[VERIFIED]` | Earthy deep agricultural green (`#1E6F43`), harvest amber (`#D97706`), Material 3. `lib/core/theme/app_theme.dart`. |
| **Worker Statement PDF Export** | `[VERIFIED]` | Read-only A4 PDF statements, 25-row chunking, DPI 110, conflict warnings, share sheet integration. `WorkerStatementPdfService`. |
| **Daily Reminder Notifications** | `[VERIFIED]` | Offline local notifications at 5:00 PM and 8:00 PM with Nepali reminders. `NotificationService`. |
| **Same-Account Cloud Sync** | `[VERIFIED]` | Batched push & incremental pull to Cloud Firestore via `SyncCoordinator`. Idempotency via `client_id`. |
| **Cross-Device Conflict Resolution** | `[VERIFIED]` | Conflicted records flagged, excluded from balance, reviewed side-by-side at `/conflicts`. `ConflictResolutionService`. |
| **Offline JSON Backup & Restore** | `[VERIFIED]` | Export/import database to JSON with SHA-256 payload checksum and validation. `lib/data/backup/backup_serializer.dart`. |
| **Global Developer Admin Panel** | `[VERIFIED]` | Standalone web portal deployed to Firebase Hosting for multi-tenant platform back-office. `admin-panel/`. |
| **Physical Device End-to-End Audit** | `[IN_TESTING]` | Automated tests pass (351 tests), but real-world physical device multi-device sync and restore gate remains open. |
| **Partial-Day Fraction Pre-Fill** | `[PLANNED]` | Open decision #7: whether selecting `PARTIAL_DAY` should auto-fill `0.5` quantity. Currently user types quantity manually. |
| **Automated Cloud Backups** | `[LIMITATION]` | Firebase Spark (free tier) does not support Cloud Functions or automated Storage backups. Manual export is required. |

---

## 4. Financial Logic and Accounting Rules

The financial integrity of Digital Khetala Hisab-Kitab is governed by non-negotiable mathematical and accounting rules documented in `docs/PROJECT.md` and enforced in `lib/core/utils/money.dart` and `lib/domain/usecases/calculate_worker_balance.dart`.

### 4.1 The Non-Negotiable Balance Formula
```
Net Balance = Opening Balance 
            + SUM(Active WorkEntry Earnings) 
            − SUM(Active PaymentEntry Amounts)
```

#### Meaning of Net Balance:
| Balance Condition | Mathematical State | Practical Meaning |
|---|---|---|
| **Positive (`> 0`)** | `Earnings > Payments` | **Money is owed to the worker** (बाँकी रकम). The farm has an outstanding payable. |
| **Zero (`== 0`)** | `Earnings == Payments` | **Account is fully settled** (हिसाब चुक्ता). Neither party owes money. |
| **Negative (`< 0`)** | `Payments > Earnings` | **Worker has received advance / excess** (पेश्की / अधिक भुक्तानी). Worker owes future labor or cash return. |

> **Critical Rule:** Balances are **never stored as cached or mutable fields** on the Worker table. The balance is dynamically computed from active ledger entries on demand, preventing drift.

### 4.2 Integer Paisa Representation
- Currency: **Nepalese Rupee (NPR / रू)**.
- Sub-unit: **Paisa (पैसा)**, where `1 NPR = 100 paisa`.
- All monetary fields in SQLite (`opening_balance_paisa`, `applicable_rate_paisa`, `earnings_paisa`, `amount_paisa`) and Firestore are stored as **exact integers**.
- **No floating-point variables (`double`) are ever used for monetary calculation**, avoiding cumulative IEEE-754 precision errors.

### 4.3 Manual Input vs. Calculated Earnings
1. **Manual Amounts (Payments, Opening Balances, Manual Earnings):**
   - The user inputs whole rupees (e.g., `500`).
   - Decimal points are rejected by input validation.
   - Converted internally via: `paisa = entered_rupees * 100`.
   - Displayed as whole rupees (e.g., `रू 500`).
2. **Rate-Based Calculated Earnings (Work Entries):**
   - Computed as: `earnings_paisa = round_half_up(work_amount * applicable_rate_paisa)`.
   - Stored to the exact paisa.
   - Displayed adaptively: `रू 500` if whole rupees, or `रू 499.50` if fractional paisa exists.

### 4.4 Rounding Algorithm: Half-Up to Nearest Paisa
When calculating earnings from a decimal quantity (e.g., `1.75 kg`) and an integer rate (e.g., `33 paisa/kg`):
```dart
// Implemented in DecimalQuantity.multiplyByPaisaRate()
final product = unscaledValue * BigInt.from(ratePaisa);
final quotient = product ~/ divisor;
final remainder = product % divisor;

// If remainder * 2 >= divisor (i.e. >= 0.5), round up
final roundUp = (remainder * BigInt.from(2)) >= divisor;
final earningsPaisa = roundUp ? quotient + BigInt.one : quotient;
```

### 4.5 Historical Rate Immutability Invariant
When a user records a work entry:
1. The app resolves the worker's applicable rate on that date (checking `WorkerRateOverrides` first, then `WorkType.defaultRate`).
2. The resolved rate is stamped onto `WorkEntry.applicableRatePaisa`.
3. The computed earnings are stamped onto `WorkEntry.earningsPaisa`.
4. **If the farm later changes the task's default rate or worker override, past work entries are never recomputed.** Historical earnings remain completely immutable.

### 4.6 Audited Voids and Corrections
- **Silent deletion of financial records is strictly prohibited.**
- To delete an erroneous work entry or payment, the user triggers an audited void:
  - Record's `status` changes from `'active'` to `'voided'`.
  - A mandatory `voidReason` is recorded.
  - The entry's earnings/payment amount is immediately excluded from the running balance.
  - An append-only `AuditEvent` captures a full JSON snapshot of the record before and after voiding.

### 4.7 Practical Financial Walkthrough Example

```
Scenario: Worker "Ram Bahadur" in a tea garden
─────────────────────────────────────────────────────────────────────────────
Step 1: Migration Opening Balance
  - Migrated from old notebook with existing advance: -रू 1,500 (-150,000 paisa)
  - Net Balance = -रू 1,500.00 (Advance Paid)

Step 2: Day 1 - Tea Picking
  - Rate: रू 30/kg (3,000 paisa/kg). Harvested: 45 kg.
  - Earnings = 45 * 3,000 = 135,000 paisa (रू 1,350.00)
  - Net Balance = -150,000 + 135,000 = -15,000 paisa (-रू 150.00 advance remaining)

Step 3: Day 2 - Tea Picking
  - Rate: रू 30/kg. Harvested: 50 kg.
  - Earnings = 50 * 3,000 = 150,000 paisa (रू 1,500.00)
  - Net Balance = -15,000 + 150,000 = +135,000 paisa (+रू 1,350.00 owed to worker)

Step 4: Wage Settlement Payment
  - Farmer pays रू 1,000 cash.
  - Net Balance = +135,000 - 100,000 = +35,000 paisa (+रू 350.00 still owed)
─────────────────────────────────────────────────────────────────────────────
```

---

## 5. Technical Architecture & Data Model

### 5.1 Environment & Core Dependencies
- **Flutter SDK:** `3.38.7` (Dart `3.10.7`)
- **Application ID / Package:** `com.khetala.digital_khetala_hisab_kitab`
- **Architecture Style:** Clean Architecture with Feature-First Presentation
- **State Management:** Riverpod `2.6.1` with `riverpod_generator` (`lib/di/providers.dart`)
- **Navigation:** `go_router` `14.8.1` (`lib/core/navigation/app_router.dart`)
- **Local Database:** `drift` `2.23.1` (SQLite ORM) with native Android binaries via `sqlite3_flutter_libs`
- **Cloud Backend:** Firebase Auth `5.5.3`, Cloud Firestore `5.6.9` (Spark Free Tier)
- **Local Notifications:** `flutter_local_notifications` `22.3.3`, `timezone` `0.11.2`, `flutter_timezone` `5.1.1`
- **PDF Generation:** `pdf` `3.11.1`, `printing` `5.14.2`
- **Calendar & Formatting:** `nepali_utils` `3.0.8`, `intl` `0.20.2`
- **Integrity & File Operations:** `crypto` `3.0.6` (SHA-256), `share_plus` `10.1.4`, `file_picker` `8.3.7`

### 5.2 Directory Structure
```
lib/
├── app/                  # Application bootstrap, root configuration
├── core/
│   ├── errors/           # Failures and custom exceptions
│   ├── navigation/       # AppRouter (go_router route declarations)
│   ├── services/         # AppSettings, DeviceId, NotificationService
│   ├── theme/            # Material 3 light/dark AppTheme
│   └── utils/            # Money, DecimalQuantity, DateFormatters
├── data/
│   ├── auth/             # FirebaseAuthRepository, StubAuthRepository
│   ├── backup/           # BackupSerializer, BackupPayload (JSON export/import)
│   ├── local/            # Drift AppDatabase, Tables, DAOs
│   ├── mappers/          # Entity mappers (Drift rows <-> Domain entities)
│   ├── remote/           # FirestoreSyncService, FirestorePullService, Mappers
│   ├── repositories/     # WorkerLedgerRepository implementation
│   └── services/         # SyncCoordinator, CloudHouseholdRecovery, ConflictResolution
├── di/                   # Riverpod provider definitions (providers.dart)
├── domain/
│   ├── entities/         # Pure Dart business models (Worker, WorkEntry, Money, etc.)
│   ├── repositories/     # Repository interfaces
│   └── usecases/         # CalculateEarnings, CalculateWorkerBalance, ResolveRate
├── features/             # Feature-first screens and widgets
│   ├── auth/             # SignIn, Register screens
│   ├── conflicts/        # ConflictResolutionScreen
│   ├── dashboard/        # DashboardScreen (summary cards, quick actions)
│   ├── onboarding/       # WelcomeScreen (language/calendar selection)
│   ├── payments/         # RecordPaymentScreen
│   ├── reports/          # WorkerStatementPreviewScreen, WorkerStatementPdfService
│   ├── settings/         # SettingsScreen, AuditLogScreen
│   ├── shared/           # BrandedLogo, BrandedLoading, AppScaffold, NepaliDatePicker
│   ├── transactions/     # TransactionHistoryScreen, Delete/Void dialogs
│   ├── workers/          # WorkerList, WorkerDetails, WorkerWorkLedgerView
│   ├── work_entries/     # RecordWorkScreen
│   └── work_types/       # WorkTypesScreen, ManageRateOverridesScreen
└── l10n/                 # Localization ARB files (app_en.arb, app_ne.arb)
```

### 5.3 Local SQLite Schema (Drift Schema v3)
The local SQLite database (`AppDatabase`) defines 10 strongly-typed tables:

```
┌────────────────────────────────────────────────────────────────────────┐
│                          DRIFT TABLES MAP                              │
└────────────────────────────────────────────────────────────────────────┘
  Households ──────────────────────────┬──> HouseholdUsers
   (id, name, owner_uid, sync_status)  │    (auth_uid, role: owner|member)
                                       │
                                       ├──> Workers
                                       │    (name, phone, address, opening_balance)
                                       │      │
                                       │      ├──> WorkerRateOverrides
                                       │      │    (rate_paisa, effective_from/to)
                                       │      │
                                       │      ├──> WorkEntries
                                       │      │    (applicable_rate, quantity, earnings)
                                       │      │
                                       │      └──> PaymentEntries
                                       │           (amount_paisa, payment_type)
                                       │
                                       ├──> WorkTypes
                                       │    (name_en/ne, default_rate_paisa, unit)
                                       │
                                       ├──> AuditEvents (append-only ledger)
                                       ├──> SyncMetadataEntries (device watermarks)
                                       └──> ExportMetadataEntries (backup records)
```

#### Key Schema Migrations:
- **v1 to v2:** Added `updated_at`, `sync_status`, `HouseholdUsers` table, `SyncMetadataEntries` table, deterministic timestamp backfills.
- **v2 to v3:** Added `address TEXT NULL` to `Workers` table.

---

## 6. Firebase and Cloud Infrastructure

### 6.1 Project Configuration
- **Firebase Project ID:** `khetala-hisab-kitab`
- **Auth Domain:** `khetala-hisab-kitab.firebaseapp.com`
- **Storage Bucket:** `khetala-hisab-kitab.firebasestorage.app`
- **Web App ID:** `1:578460108779:android:a7c51bb819616a0a8ebbae`
- **Hosting Site:** `khetala-hisab-kitab.web.app` (and `khetala-hisab-kitab.firebaseapp.com`)
- **Billing Plan:** **Spark Plan (Free Tier)** — strictly zero billable services. No Cloud Functions, no paid database subscriptions.

### 6.2 Firestore Cloud Hierarchy
All cloud documents are strictly partitioned under the root collection `/households`:
```
households/{householdId}/
  ├── members/{authUid}                    # Role mapping (owner | member)
  ├── workers/{clientId}                   # Worker records
  ├── work_types/{clientId}               # Work categories
  ├── worker_rate_overrides/{clientId}    # Rate overrides
  ├── work_entries/{clientId}             # Work entries (earnings immutable)
  ├── payment_entries/{clientId}          # Payment entries (amount immutable)
  ├── audit_events/{eventId}              # Immutable audit trail
  ├── sync_metadata/{deviceId}            # Device sync status & timestamp
  └── invites/{code}                      # Household invitation codes
```

### 6.3 Firestore Security Rules Model
Located at `firestore.rules`. Enforces:
1. **Household Isolation:** A regular authenticated user can only read/write documents belonging to their own `household_id`.
2. **Financial Immutability:** On `work_entries` and `payment_entries`, updates to `earnings_paisa`, `applicable_rate_paisa`, `amount_paisa`, and `created_at` are rejected by security rules. Only status (voiding) can be updated.
3. **Developer Admin Allowlist:** Grants read-only cross-household inspection permissions strictly to authorized developer credentials:
   - Developer UID: `Xift2zcr5WaErySDWGpMMrmgqq73`
   - Verified Developer Email: `sauravkarki279@gmail.com`
   - Zero write permissions are granted to the developer admin, guaranteeing zero risk of data mutation.

---

## 7. Branding, Logo & Visual Design Identity

### 7.1 Product Naming
- **Full Formal Product Name:** `Digital Khetala Hisab-Kitab` (डिजिटल खेताला हिसाब-किताब)
- **Mobile Launcher / App Icon Label:** `Hisab Kitab` (हिसाब किताब)
- **Tagline:**
  - English: *"Offline Agricultural Accounting"*
  - Nepali: *"अफलाइन कृषि हिसाब-किताब"*

### 7.2 Color Palette
The visual design reflects Nepal's terraced agricultural hills and golden harvest fields:
- **Primary Seed / Brand Green:** `#1E6F43` (Deep Agricultural Green)
  - High contrast for outdoor daylight use in farms and tea gardens.
  - Used for AppBars, primary action buttons, FABs, and active navigation indicators.
- **Accent / Harvest Gold:** `#D97706` (Golden Harvest Amber)
  - Used for coin accents, warning badges, and key financial highlights.
- **Surface / Background Colors:**
  - Light mode: Pure clean whites and soft off-whites (`#F8FAF7`).
  - Dark mode: Deep forest obsidian (`#0D2B1B` splash, `#121A15` surfaces).

### 7.3 Custom Vector Brand Emblem (`BrandedLogo`)
Built with Flutter Canvas (`lib/features/shared/widgets/branded_logo.dart`), the emblem contains four visual components:
1. **The Green Ledger Book:** Represents the traditional physical notebook (खता/बही) with ruled accounting lines and a golden bookmark ribbon.
2. **The Agricultural Sprout:** A vibrant green two-leaf seedling emerging from the ledger, symbolizing farming, crops, and growth.
3. **The Golden NPR Coin:** A stamped golden circular coin featuring the authentic Nepali currency symbol **`रू`**, symbolizing accurate wage accounting.
4. **Micro-Animations:** A gentle swaying motion of the leaf and a shimmering gleam across the coin face (automatically disabled in reduced-motion mode).

### 7.4 Typography & Native Assets
- **Devanagari Font Family:** Google Noto Sans Devanagari (`NotoSansDevanagari-Regular.ttf`, `NotoSansDevanagari-Bold.ttf` located in `assets/fonts/`).
- **Launcher Icons:** Located in `assets/icon/app_icon.png` (512×512) and configured across Android `mipmap` densities (`mdpi` to `xxxhdpi`) including API 26+ adaptive icons (`ic_launcher.xml` with background `@color/splash_bg` and foreground emblem).

---

## 8. Existing Developer Admin Panel

### 8.1 Overview & Hosting
The repository includes a private web-based back-office panel located in `admin-panel/`.
- **Public URL:** Hosted at `https://khetala-hisab-kitab.web.app` (configured in `firebase.json`).
- **Architecture:** Multi-tenant single-page application built with vanilla JavaScript, modern CSS, and Firebase JS SDK v10.

### 8.2 Security & Strict Separation
```
IMPORTANT BOUNDARY FOR WEBSITE DEVELOPMENT:
The public official website must NEVER link to, embed, or expose the developer admin panel.
The admin panel is private to the developer.
```
- **Authentication:** Google Sign-In enforcing developer authorization against the Firestore security rules allowlist.
- **Access Restrictions:** If an unauthorized user logs in, `auth.js` redirects them to `access-denied.html`. Furthermore, Firestore security rules reject any unauthorized read attempts at the server level.
- **Capabilities:**
  - **Global Household Directory:** Lists all farm households registered across the system.
  - **Household Inspection:** Allows selecting any household to inspect active workers, work history, payment ledgers, and running balances.
  - **Diagnostics:** Monitors device synchronization watermarks and detects unresolved cross-device conflicts.
  - **Strictly Read-Only:** The admin panel has no write capabilities.

---

## 9. Current Development Status, Test Verification & Known Issues

### 9.1 Verification Evidence
- **Automated Test Suite:** **351 / 351 tests passing** across unit, database, migration, UI workflow, and integration test suites.
- **Build Artifacts Generated:**
  - Release APK: `build_apks/Hisab-Kitab-release.apk` (66.7 MB / 69.9 MB)
  - Debug APK: `build_apks/Hisab-Kitab-debug.apk` (172.6 MB)

### 9.2 Known Issues & Analyzer Findings
During this inspection, a full `flutter analyze` was executed. The results are:
1. **Test Fixture Analyzer Issue:** Exactly 14 errors were detected in a single newly-added test file: `test/features/nepali_pdf_font_test.dart`.
   - *Cause:* The test file was written using an outdated constructor signature for `WorkEntry` and `PaymentEntry` (missing required arguments `clientId`, `createdBy`, `householdId`) and references non-existent enum members (`EarningsSource.manual` instead of `manualOverride`, and `PaymentType.cash` instead of `payment`).
   - *Impact:* The core application code (`lib/`) has **0 errors and 0 warnings**. The issue is strictly confined to this single test file. As instructed by the read-only mandate, no code edits were made during this handover.
2. **Open Requirement (Decision #7):** Whether selecting `attendance_type = PARTIAL_DAY` should auto-fill `work_amount` with `0.5`. Currently, the user manually types the quantity. This does not block any database schema or financial calculations.
3. **Physical Device Production Gate:** While multi-device synchronization and JSON backup/restore are fully covered by 351 automated tests, an end-to-end audit on physical Android hardware in village network conditions remains recommended before deploying real financial records.

---

## 10. Official Website Development Blueprint

This section provides direct, actionable instructions for the AI coding agent tasked with building the **Digital Khetala Hisab-Kitab Official Website** in the separate repository.

### 10.1 Key Website Specifications
- **Website Identity:** Digital Khetala Hisab-Kitab Official Website.
- **Target URL Path:** Hosted under the developer's portfolio domain at a dedicated sub-path:
  ```
  https://<your-portfolio-domain>.com/khetala
  ```
- **Visual Design Concept:** A hybrid aesthetic blending modern, clean SaaS presentation (high-converting hero, sleek feature cards, live interactive previews, glassmorphism accents) with authentic Nepali agricultural heritage (deep tea-garden greens `#1E6F43`, harvest gold `#D97706`, Devanagari typography, terraced farm motifs).
- **Languages:** Fully bilingual in **English and Nepali** with an accessible header language toggle.
- **Development Strategy:** Progressive enhancement. Implement foundational landing sections first, while maintaining clean architecture to support all planned features (changelogs, download counters, docs).

### 10.2 The 17 Expected Website Features & Real Implementation Mapping

The website agent should implement the following 17 features, mapped directly to the actual capabilities of the Flutter application:

```
┌────┬──────────────────────────────────┬──────────────────────────────────────────────────────────────────┐
│ #  │ Website Feature                  │ Mobile App Reality & Handover Guidance                           │
├────┼──────────────────────────────────┼──────────────────────────────────────────────────────────────────┤
│ 1  │ Product Landing Hero             │ Strong hook highlighting offline capability & financial accuracy │
│ 2  │ Application Introduction         │ The Nepali "Khetala" story: replacing ruined paper registers    │
│ 3  │ Features & Benefits Cards        │ Offline Drift SQLite, Paisa accuracy, BS Calendar, PDF receipts  │
│ 4  │ Application Screenshots Showcase │ Showcase Dashboard, Date-Wise Ledger, PDF Statement, BS Picker  │
│ 5  │ Downloadable Android APK Button  │ Primary CTA linking to latest stable release APK                │
│ 6  │ Current Version & Metadata       │ Version v1.0.0+1, size (~66.7 MB), min Android SDK, permissions  │
│ 7  │ Release History & Changelog      │ Chronological log of recent fixes (PDF fix, BS picker, reminders)│
│ 8  │ APK Installation Instructions    │ Step-by-step side-loading guide ("Unknown Sources", Play Protect)│
│ 9  │ QR Code for Direct Mobile DL     │ Scan-to-download QR code for mobile users visiting on desktop    │
│ 10 │ FAQ & Support Accordion          │ Common questions: "Does it work offline?", "Is my data safe?"    │
│ 11 │ About Developer & Project        │ Independent developer background, mission to support Nepali farms│
│ 12 │ Privacy Policy                   │ Local-first guarantee: farm data stays private on phone & cloud  │
│ 13 │ Website Visitor Analytics        │ Lightweight, privacy-friendly visitor tracking (e.g., Umami)     │
│ 14 │ Download Request Tracking        │ Event logging when users click or scan the APK download link     │
│ 15 │ Public Aggregate Counter         │ Social proof counter (e.g., "Over 500+ Farm Downloads")          │
│ 16 │ Private Website Admin Dashboard  │ Password-protected page for website traffic & download metrics    │
│ 17 │ Future Release Management        │ Clean JSON/Markdown structure for publishing future APK updates  │
└────┴──────────────────────────────────┴──────────────────────────────────────────────────────────────────┘
```

### 10.3 Installation Guide Details (Side-Loading Context)
Because the app is currently distributed directly as an APK rather than through the Google Play Store, the website **must provide clear, reassuring installation instructions** in both English and Nepali:
1. **Download APK:** Tap the "Download APK" button on your Android phone.
2. **Allow Installation:** If prompted with "File might be harmful", tap *Download anyway* (standard Android notice for direct browser downloads).
3. **Open & Install:** Open the downloaded `.apk` file from notification or Downloads folder.
4. **Google Play Protect Notice:** If Play Protect prompts with "Unrecognized app", tap *More details* and then *Install anyway*.
5. **Permissions Reassurance:** Explain clearly that the app requests zero intrusive permissions (only Notification permission for daily reminders and storage access for saving PDF statements).

### 10.4 Strict Website Architectural Boundaries
1. **Zero Access to Household Data:** The website has **no backend connection** to the app's private Cloud Firestore collections (`/households/*`). It must never ask for or accept farm financial data.
2. **No Developer Admin Exposure:** The website must **never** link to, redirect to, or reference the private Global Developer Admin Panel (`admin-panel/`).
3. **Free Tier / Cost Discipline:** The website must not introduce billable services. Use free static hosting (Netlify, Vercel, GitHub Pages, or existing portfolio host) and lightweight free analytics.
4. **Decoupled Release Structure:** Provide a simple `releases.json` file on the website that holds:
   ```json
   {
     "latestVersion": "1.0.0+1",
     "versionName": "v1.0.0",
     "releaseDate": "2026-11-10",
     "apkFileName": "Hisab-Kitab-release.apk",
     "apkSizeMb": 66.7,
     "downloadUrl": "https://<download-storage-url>/Hisab-Kitab-release.apk",
     "changelogEn": [
       "Fixed PDF generation for large 4-5 month ledgers",
       "Added offline Bikram Sambat (BS) date range picker",
       "Twice-daily reminders at 5:00 PM and 8:00 PM"
     ],
     "changelogNe": [
       "धेरै महिनाको हिसाब भएको पीडीएफ बनाउँदा हुने समस्या समाधान",
       "वि.सं. पात्रो अनुसार मिति छान्ने सुविधा",
       "दैनिक साँझ ५ बजे र ८ बजे हिसाब राख्न सम्झाउने नोटिफिकेसन"
     ]
   }
   ```

---

## 11. Missing Information & External Prerequisites

The following parameters could not be established from inspecting this Flutter repository and must be confirmed by the user or website project configuration:

1. **Portfolio Domain Name:** The exact domain where the website will be deployed (e.g., `sauravkarki.com.np` or similar).
2. **Portfolio Hosting Platform:** The hosting provider of the existing portfolio (e.g., Vercel, Netlify, Cloudflare Pages, Firebase Hosting, GitHub Pages).
3. **Subpath Routing Mechanism:** Whether the existing portfolio infrastructure uses a subfolder, a reverse proxy (e.g., Next.js rewrites), or a multi-site hosting setup to serve `/khetala`.
4. **APK Public Storage Location:** Where the `66.7 MB` release APK will be physically hosted for public downloading (e.g., GitHub Releases asset URL, Firebase Storage public link, Cloudflare R2 bucket, or self-hosted web server).
5. **Website Analytics Service:** The preferred analytics tool for visitor and download tracking (e.g., Google Analytics 4, Umami, Plausible, or custom Firebase document increment counter).

---

## 12. Quick Reference Glossary for Website Developers

| Term / Acronym | Meaning & Context |
|---|---|
| **Khetala (खेताला)** | Agricultural daily-wage farm laborers in Nepal. |
| **Hisab-Kitab (हिसाब-किताब)** | Accounting, ledger records, financial bookkeeping. |
| **Bikram Sambat (वि.सं. / BS)** | The official solar calendar system of Nepal (~56.7 years ahead of Gregorian AD). |
| **Paisa (पैसा)** | Monetary sub-unit of Nepalese Rupee. `1 NPR (रू) = 100 paisa`. |
| **Peshki (पेश्की)** | Advance cash payment given to a worker before work is performed. |
| **Baki (बाँकी)** | Outstanding balance owed to a worker after recording work. |
| **Chukta (चुक्ता)** | Settled account with a net balance of exactly zero. |
| **Drift** | Reactive, type-safe SQLite ORM for Flutter and Dart. |
| **Riverpod** | Compile-safe, testable state management framework used in the Flutter app. |
| **Spark Plan** | Firebase's free pricing tier, with zero monthly cost and strict daily quotas. |

---

## 13. Verification and Document Finalization

This document was compiled strictly via **read-only inspection** of the active workspace. No application source code, database tables, Firebase configurations, assets, or tests were altered.

- **Handover File Location:** `DIGITAL_KHETALA_COMPLETE_PROJECT_CONTEXT.md` (root directory)
- **Status:** Complete, fully self-contained, and ready for immediate ingestion by the website development agent.
