# docs/PROJECT.md — Product Requirements

**This is the single source of truth for all product requirements.**
Confirmed requirements in this file must not be contradicted elsewhere. See `docs/BRAIN.md` for open decisions.

---

## Purpose and Platform

Digitize an existing handwritten worker-accounting notebook used to manage agricultural and daily-wage workers. The application must preserve the established accounting workflows and rules already in use, not replace them with a different system.

- **Platform:** Flutter mobile application, initially targeting Android.
- **Language interfaces:** English and Nepali.
- **Date display:** Both Bikram Sambat (BS) and Gregorian (AD). Dates are stored in a single consistent internal format and converted for display.

---

## Users and Authentication

- Support **Google Sign-In** and **email/password** authentication.
- Keep users securely signed in between app launches (persistent session).
- Allow authorized family members to access the **same household records** on multiple devices.
- Enforce **household-level access permissions**: a user belongs to a household and can access only that household's records.
- Administrative operations are restricted to the household owner (see Administration and Recovery).

---

## Workers and Work Records

### Worker Profiles
- Each worker has a profile and an individual account history.
- Worker records persist even when no recent work has been entered.

### Work Types
- Supported work types include: **tea picking**, **carrying tea**, **potato planting**, **tea-garden clearing**.
- Users may **add new work types** at any time.
- The list of work types is configurable, not hardcoded.

### Rate Rules
- Each work type has a **default rate**.
- Individual workers may have **worker-specific rate overrides** for any work type.
- The rate applicable at the time of entry is **recorded on the work entry itself**, so future rate changes never retroactively modify historical earnings.

### Work Entry Fields
Each work entry must store:
- Work date
- Worker
- Work type
- Applicable rate (captured at entry time)
- Work amount (quantity/duration in the unit relevant to the work type)
- Attendance or duration details (full-day, partial-day, or manually entered amount)
- Notes (optional)

### Amount Calculation
- Support **full-day**, **partial-day**, and **manually entered** work amounts.
- When the user explicitly selects it, allow calculation of the monetary amount from the configured rate and the recorded amount.
- **Do not invent an hourly conversion rule.** The conversion logic must be confirmed before implementation.

---

## Accounting and Payments

### Ledger Structure
- Maintain **separate work ledgers and payment ledgers** per worker.
- Work entries and payment entries are distinct record types.

### Payment Flexibility
- Record work **without immediate payment**.
- Record payments **before** corresponding work has been entered (advances).
- Support **partial payments**, **full payments**, **advances**, and **excess payments**.

### Balance Calculation — Non-Negotiable

```
Net balance = total recorded earnings − total payments
```

| Balance | Meaning |
|---|---|
| Positive | Money is owed **to** the worker |
| Zero | Account is fully settled |
| Negative | Worker has received more than recorded earnings (advance / excess payment) |

- Display advances and negative balances **clearly and explicitly** — never hide or suppress them.

### Opening Balances
- Support entry of **opening balances** when migrating existing handwritten notebook records into the application.

### Financial History and Corrections
- **Never silently delete financial transactions.**
- Corrections, cancellations, and reversals must be implemented as **audited corrections, reversals, or voids** that preserve the complete history.

### Monetary Arithmetic
- Use **reliable monetary arithmetic** (no floating-point ambiguity).
- Apply **consistent rounding rules** — the specific rounding rule must be confirmed before implementation.

---

## Dashboard and Reports

### Dashboard
The main dashboard displays:
- Total active worker count
- Daily entries (today's work entries)
- Outstanding balances summary
- Payments made in the current month
- Quick-action shortcuts to common operations

### Worker Profile View
Each worker's detail page shows:
- Complete work history
- Complete payment history
- Current balance (calculated from ledger)

### Search and Date-Range Reports
- Support date-range filtering of records.
- Support searching for workers by name.
- Support generating reports for selected date ranges.

### PDF Statements and Receipts
A worker statement PDF must include:
- Household/business name
- Worker name and ID
- Date range of the statement
- Detailed work entries with dates, work type, rate, and amount
- Payment entries with dates and amounts
- Opening balance (if applicable)
- Closing balance
- Any advances or excess payments, clearly labelled

> **Critical rule:** Generating a PDF statement must **never** mark an account as paid or settled. PDF generation is a read-only reporting operation.

Export/download of generated PDFs must be supported.

---

## Offline Operation and Synchronization

- Users must be able to **enter and view records without an internet connection**.
- Records are **durably saved locally** on the device.
- Records synchronize with the cloud **when connectivity returns**.
- **Duplicate prevention:** The system must prevent duplicate records from being created during synchronization.
- **Conflict handling:** Synchronization conflicts must be resolved safely, with no silent data loss.
- **Status visibility:** The application must show meaningful synchronization status and surface synchronization errors.
- Cloud synchronization alone is **not** a backup. Independent backups are required (see Administration and Recovery).

---

## Administration and Recovery

### Administrative Panel
A protected administrative capability, accessible only to the household owner, must provide:
- Backup status and last backup timestamp
- System health indicators
- Sync failure and error log
- Audit history viewer
- Recovery options

### Authorization and Confirmation
- All **destructive operations** (deletes, resets, restores) must require explicit owner authorization and a confirmation step.
- **Worker Archival vs. Deletion:** Archiving is the default action that hides workers from active lists while preserving all historical accounting records, work entries, and balances. Permanent deletion is strictly prohibited for workers with financial history; clean workers (0 records) require explicit account-owner re-authentication before permanent deletion.
- **Work Entry Deletion:** Work entries are deleted via audited voids (`status: voided`), immediately recalculating earnings and balances while maintaining an immutable historical audit trail.

### Backups
- Support **independent backups** stored separately from the primary cloud data store.
- Support **backup integrity verification** (detect corrupted or incomplete backups before relying on them).
- Support **tested restoration** — the restore workflow must be exercised; restoration procedures that have not been tested do not count.
- Design the backup strategy to handle: phone loss, accidental data changes, data corruption, extended offline periods, and cloud-data loss.

> **Critical gate:** The application is **not ready for real financial use** until critical backup and recovery workflows have been tested end-to-end.

---

## Localization

- All user-visible strings must be externalized and available in **English and Nepali**.
- Date display must respect the user's chosen calendar system (BS or AD).
- Currency display formatting must match local conventions.
