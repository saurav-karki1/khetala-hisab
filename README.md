# Digital Khetala Hisab-Kitab

A Flutter mobile application that digitizes an existing handwritten accounting notebook used to track work records and payments for agricultural and daily-wage workers.

---

## Project Status

**Phase: Architecture confirmed. Flutter project initializing.**

All architectural decisions are final. The project runs on free-tier services only (Firebase Spark plan). No paid services, billing accounts, or subscriptions are required. See [`docs/BRAIN.md`](docs/BRAIN.md) for current state.

---

## What This App Does

- Records daily work entries for agricultural workers (tea picking, carrying tea, potato planting, tea-garden clearing, and configurable custom types).
- Maintains a separate payment ledger per worker.
- Calculates live balances: `Net balance = total earnings − total payments` (always from ledger records, never cached).
- Generates printable PDF statements with full work, rate, and payment history.
- Saves records locally when offline; synchronizes with Firestore when connectivity returns.
- Supports Bikram Sambat (BS) and Gregorian (AD) date display.
- Supports English and Nepali interfaces.
- Exports data to a JSON backup file that the user stores externally (Google Drive, email, USB).

---

## Technology Overview

| Layer | Technology | Status |
|---|---|---|
| Mobile framework | Flutter 3.38.7 / Dart 3.10.7 (Android first) | **Confirmed** |
| Local persistence | `drift` (SQLite ORM) — primary data store | **Confirmed** |
| Cloud sync | Firebase Firestore (free Spark plan) | **Confirmed** |
| Authentication | Firebase Auth — Google Sign-In + Email/Password (free) | **Confirmed** |
| Backup | Manual JSON export/import — user stores file externally | **Confirmed** |
| PDF generation | `pdf` + `printing` packages (on-device) | **Confirmed** |
| State management | Riverpod with `riverpod_generator` | **Confirmed** |
| Routing | `go_router` | **Confirmed** |
| Localization | Flutter `intl` + ARB files (English, Nepali) | **Confirmed** |
| Calendar conversion | `nepali_utils` (BS↔AD) | **Pending vetting** |

> **No paid services.** Cloud Functions and Cloud Storage are not used. This is a documented limitation — see [`docs/TECHNICAL.md`](docs/TECHNICAL.md#free-tier-limitations-summary).

---

## Monetary Rules

| Rule | Value |
|---|---|
| Currency | NPR (Nepalese Rupee) |
| Internal storage | Integer paisa (1 NPR = 100 paisa) |
| Manual input (payments, opening balance) | Whole rupees; stored as rupees × 100 |
| Calculated earnings | `round_half_up(work_amount × rate)`; displayed to nearest paisa |

---

## Full Requirements

See [`docs/PROJECT.md`](docs/PROJECT.md).

---

## Setup and Run

> Flutter SDK: **3.38.7** (Dart 3.10.7)

```bash
# 1. Get dependencies (after pubspec.yaml is populated)
flutter pub get

# 2. Run on connected Android device or emulator
flutter run

# 3. Run tests
flutter test
```

> Firebase configuration (`google-services.json`) is required before the app can authenticate or sync. This file must be obtained from the Firebase Console and placed in `android/app/`. It contains no secret keys and may be committed to source control. The Firebase project uses the free Spark plan — no billing account is linked.

---

## Documentation

| File | Purpose |
|---|---|
| [`AGENTS.md`](AGENTS.md) | Persistent instructions for the coding agent |
| [`docs/PROJECT.md`](docs/PROJECT.md) | Product requirements (source of truth) |
| [`docs/TECHNICAL.md`](docs/TECHNICAL.md) | Architecture, data model, free-tier limitations |
| [`docs/BRAIN.md`](docs/BRAIN.md) | Current project state, decisions, and next steps |
