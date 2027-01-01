# AGENTS.md — Persistent Instructions for the Coding Agent

These instructions apply to every task performed on this project. Read them at the start of any substantial work session.

---

## Before Starting Any Substantial Task

1. Read `docs/PROJECT.md` — the single source of truth for product requirements.
2. Read `docs/TECHNICAL.md` — all confirmed and proposed technical decisions.
3. Read `docs/BRAIN.md` — current project state, decisions, blockers, and next steps.

Do not skip this step. Requirements and architecture decisions change; always read the latest versions.

---

## Requirements and Business Rules

- Follow only **confirmed** requirements and accounting rules from `docs/PROJECT.md`.
- **Never invent business rules** when a decision is unresolved. Instead, document the open question in `docs/BRAIN.md` and stop.
- Do not ask the user to repeat requirements that have already been established and documented.
- Clearly distinguish confirmed requirements from your own proposed technical decisions in all documentation and code comments.

---

## Code Quality

- Use modular, maintainable Flutter code organized according to `docs/TECHNICAL.md`.
- Avoid unnecessary dependencies. Justify every new package added to `pubspec.yaml`.
- Follow the agreed architecture; do not introduce unplanned patterns without discussion.

---

## Financial Accuracy and Data Integrity

- **Prioritize financial accuracy, data integrity, offline reliability, and recovery above all else.**
- Never silently discard, duplicate, overwrite, or miscalculate financial records.
- Use reliable monetary arithmetic and consistent rounding rules (see `docs/TECHNICAL.md`).
- Preserve financial history through audited corrections, reversals, or voids — never silent deletes.
- The balance formula is non-negotiable:
  ```
  Net balance = total recorded earnings − total payments
  ```
  Positive = owed to worker. Zero = settled. Negative = worker received more than earnings.

---

## Testing

- Write and run appropriate tests for **all** financial calculations and critical workflows.
- Do not claim a feature, test, synchronization process, backup, or restore operation works unless it has actually been verified and tests pass.
- Automated tests must cover: accounting calculations, offline entry, synchronization, and recovery paths.

---

## Documentation Maintenance

- Update `docs/BRAIN.md` whenever implementation status, decisions, blockers, or next steps change.
- Keep all documentation concise and consistent. Do not let `docs/BRAIN.md` become a duplicate of `docs/PROJECT.md`.
- Record unresolved technical decisions rather than making unsupported assumptions.

---

## Security

- Do not expose credentials, private keys, or privileged backend secrets in the mobile application.
- All administrative and destructive operations must be protected with appropriate authorization and confirmation flows (see `docs/PROJECT.md` — Administration and Recovery).

---

## Completion Criteria for Any Task

Before marking a task complete:
- Verify that financial calculations are tested and correct.
- Verify that offline behavior is tested.
- Verify that no existing data or tests have been broken.
- Update `docs/BRAIN.md` with the new state.
