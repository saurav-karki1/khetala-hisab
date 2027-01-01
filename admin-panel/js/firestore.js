/**
 * js/firestore.js
 * ───────────────
 * Read-only Firestore query helpers for the Hisab Kitab Admin Panel.
 *
 * INVARIANTS:
 *  • This module contains NO write operations (no setDoc, addDoc, updateDoc,
 *    deleteDoc, or batch writes). If added by mistake, Firestore security
 *    rules would reject them regardless.
 *  • All queries are scoped to a single householdId supplied by auth.js.
 *    No cross-household reads are possible.
 *  • Balance calculations are performed here in JS using the exact same
 *    formula as the Flutter app:
 *      balance = opening_balance_paisa
 *              + SUM(work_entries.earnings_paisa WHERE status='active')
 *              − SUM(payment_entries.amount_paisa WHERE status='active')
 *  • All monetary values from Firestore are in paisa (integer). Display
 *    helpers convert to NPR for display.
 *  • These functions read CLOUD-SYNCED records only. Records still pending
 *    on the phone's local SQLite are NOT visible here.
 *
 * Free-tier Firestore limits: 50,000 reads/day, 1 GiB storage.
 * For this household scale (100s of workers, 1000s of records) normal
 * panel usage will stay well within the free tier.
 */

import {
  getFirestore,
  collection,
  collectionGroup,
  doc,
  getDoc,
  getDocs,
  query,
  where,
  orderBy,
  limit,
  startAfter,
} from 'https://www.gstatic.com/firebasejs/10.12.0/firebase-firestore.js';
import { db } from './auth.js';

// ── Money helpers ────────────────────────────────────────────────

/**
 * Format an integer paisa value as NPR display string.
 * Examples: 15000 → "रू 150", 15050 → "रू 150.50"
 */
export function formatMoney(paisa) {
  if (typeof paisa !== 'number') return '—';
  const rupees = paisa / 100;
  const whole = Math.floor(Math.abs(rupees));
  const frac  = Math.abs(rupees) - whole;
  const sign  = paisa < 0 ? '-' : '';
  if (frac === 0) {
    return `${sign}रू ${whole.toLocaleString('ne-NP')}`;
  }
  // Show paisa as 2 decimal places
  return `${sign}रू ${Math.abs(rupees).toFixed(2)}`;
}

/**
 * Classify a paisa balance for display.
 * Returns { css, label } where css is the money CSS class.
 */
export function classifyBalance(paisa) {
  if (paisa > 0)  return { css: 'money-positive', label: 'Owed to worker' };
  if (paisa < 0)  return { css: 'money-negative', label: 'Advance / excess' };
  return { css: 'money-zero', label: 'Settled' };
}

/**
 * Compute the balance for a worker from Firestore record arrays.
 * This mirrors the Flutter CalculateWorkerBalance use-case exactly.
 *
 *   balance = opening_balance_paisa
 *           + SUM(active work_entries.earnings_paisa)
 *           − SUM(active payment_entries.amount_paisa)
 *
 * Conflicted records are EXCLUDED (same as Flutter app behaviour).
 */
export function computeBalance(worker, workEntries, paymentEntries) {
  const opening = worker.opening_balance_paisa ?? 0;

  const earnings = workEntries
    .filter(e => e.status === 'active' && e.sync_status !== 'conflict')
    .reduce((sum, e) => sum + (e.earnings_paisa ?? 0), 0);

  const payments = paymentEntries
    .filter(p => p.status === 'active' && p.sync_status !== 'conflict')
    .reduce((sum, p) => sum + (p.amount_paisa ?? 0), 0);

  const hasConflicts =
    workEntries.some(e => e.sync_status === 'conflict') ||
    paymentEntries.some(p => p.sync_status === 'conflict');

  return { balance: opening + earnings - payments, hasConflicts };
}

// ── Timestamp helpers ────────────────────────────────────────────

/** Convert a Firestore Timestamp or epoch-ms number to a Date. */
export function toDate(val) {
  if (!val) return null;
  if (val?.toDate) return val.toDate();               // Firestore Timestamp
  if (typeof val === 'number') return new Date(val);  // epoch ms
  return null;
}

/** Format a Date (or Firestore Timestamp) as a locale string. */
export function formatDate(val) {
  const d = toDate(val);
  if (!d) return '—';
  return d.toLocaleString('en-NP', {
    year: 'numeric', month: 'short', day: 'numeric',
    hour: '2-digit', minute: '2-digit',
  });
}

/** Format a Date as date-only string. */
export function formatDateOnly(val) {
  const d = toDate(val);
  if (!d) return '—';
  return d.toLocaleDateString('en-NP', {
    year: 'numeric', month: 'short', day: 'numeric',
  });
}

// ── Household ────────────────────────────────────────────────────

/**
 * Load all registered households across the application, deduplicated by owner account.
 * Permitted exclusively for Developer Admin via firestore.rules.
 *
 * Guarantees that each account appears exactly once, pointing to their active/primary
 * household (prioritizing default-household-01 or the earliest created record).
 */
export async function loadAllHouseholds() {
  const snap = await getDocs(collection(db, 'households'));
  const docs = snap.docs.map(d => ({ id: d.id, ...d.data() }));

  // Group by owner_uid (or ownerUserId) so 1 account = 1 entry
  const grouped = new Map();
  for (const h of docs) {
    const owner = h.owner_uid || h.ownerUserId || 'unknown';
    if (!grouped.has(owner)) {
      grouped.set(owner, []);
    }
    grouped.get(owner).push(h);
  }

  const primaryHouseholds = [];
  for (const [owner, list] of grouped.entries()) {
    list.sort((a, b) => {
      // 1. Give priority to default-household-01
      if (a.id === 'default-household-01') return -1;
      if (b.id === 'default-household-01') return 1;
      // 2. Otherwise sort by created_at ascending (the first/original household)
      const timeA = toDate(a.created_at)?.getTime() || 0;
      const timeB = toDate(b.created_at)?.getTime() || 0;
      return timeA - timeB;
    });

    const primary = list[0];
    primary.duplicateCount = list.length;
    primary.allHouseholdIds = list.map(item => item.id);
    primaryHouseholds.push(primary);
  }

  primaryHouseholds.sort((a, b) => {
    const timeA = toDate(a.created_at)?.getTime() || 0;
    const timeB = toDate(b.created_at)?.getTime() || 0;
    return timeB - timeA;
  });

  return primaryHouseholds;
}

/**
 * Load the household document.
 * Returns Firestore document data or null.
 */
export async function loadHousehold(householdId) {
  const snap = await getDoc(doc(db, 'households', householdId));
  return snap.exists() ? { id: snap.id, ...snap.data() } : null;
}

// ── Workers ──────────────────────────────────────────────────────

/**
 * Load all workers for a household from Firestore.
 * Returns array of worker objects with their Firestore document data.
 *
 * NOTE: Returns both active and inactive workers so the admin can
 * inspect the complete household picture.
 */
export async function loadWorkers(householdId) {
  const snap = await getDocs(
    query(
      collection(db, 'households', householdId, 'workers'),
      orderBy('name'),
    ),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

/**
 * Load a single worker document by client_id.
 */
export async function loadWorker(householdId, clientId) {
  const snap = await getDoc(
    doc(db, 'households', householdId, 'workers', clientId),
  );
  return snap.exists() ? { id: snap.id, ...snap.data() } : null;
}

// ── Work Types ───────────────────────────────────────────────────

/** Load all work types for a household. */
export async function loadWorkTypes(householdId) {
  const snap = await getDocs(
    collection(db, 'households', householdId, 'work_types'),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

// ── Work Entries ─────────────────────────────────────────────────

/**
 * Load all work entries for a specific worker.
 * Ordered by work_date descending for display.
 */
export async function loadWorkEntries(householdId, workerId) {
  const snap = await getDocs(
    query(
      collection(db, 'households', householdId, 'work_entries'),
      where('worker_id', '==', workerId),
      orderBy('work_date', 'desc'),
    ),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

/**
 * Load ALL work entries for the household (for export).
 * This may be a large read — use only for full export download.
 */
export async function loadAllWorkEntries(householdId) {
  const snap = await getDocs(
    collection(db, 'households', householdId, 'work_entries'),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

// ── Payment Entries ──────────────────────────────────────────────

/**
 * Load all payment entries for a specific worker.
 */
export async function loadPaymentEntries(householdId, workerId) {
  const snap = await getDocs(
    query(
      collection(db, 'households', householdId, 'payment_entries'),
      where('worker_id', '==', workerId),
      orderBy('payment_date', 'desc'),
    ),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

/**
 * Load ALL payment entries for the household (for export).
 */
export async function loadAllPaymentEntries(householdId) {
  const snap = await getDocs(
    collection(db, 'households', householdId, 'payment_entries'),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

// ── Rate Overrides ───────────────────────────────────────────────

/** Load all worker rate overrides for the household (for export). */
export async function loadAllRateOverrides(householdId) {
  const snap = await getDocs(
    collection(db, 'households', householdId, 'worker_rate_overrides'),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

// ── Audit Events ─────────────────────────────────────────────────

/**
 * Load a page of audit events, ordered by timestamp descending.
 *
 * @param householdId  The household scope.
 * @param pageSize     Events per page (default 50).
 * @param lastDoc      Firestore document cursor for pagination.
 * @param filterAction Optional action filter string (e.g. 'void').
 * @param filterEntity Optional entity_type filter string.
 *
 * Returns { events, lastDoc } where lastDoc can be passed to next call.
 */
export async function loadAuditEvents(
  householdId,
  { pageSize = 50, lastDoc = null, filterAction = '', filterEntity = '' } = {},
) {
  let q = query(
    collection(db, 'households', householdId, 'audit_events'),
    orderBy('timestamp', 'desc'),
  );

  if (filterAction)  q = query(q, where('action', '==', filterAction));
  if (filterEntity)  q = query(q, where('entity_type', '==', filterEntity));

  q = query(q, limit(pageSize));
  if (lastDoc) q = query(q, startAfter(lastDoc));

  const snap = await getDocs(q);
  const events = snap.docs.map(d => ({ id: d.id, ...d.data() }));
  return {
    events,
    lastDoc: snap.docs.length > 0 ? snap.docs[snap.docs.length - 1] : null,
    hasMore: snap.docs.length === pageSize,
  };
}

/** Load all audit events for a household (for export). */
export async function loadAllAuditEvents(householdId) {
  const snap = await getDocs(
    query(
      collection(db, 'households', householdId, 'audit_events'),
      orderBy('timestamp', 'desc'),
    ),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

// ── Sync Metadata ────────────────────────────────────────────────

/**
 * Load sync metadata for all devices in this household.
 * Each document represents one device's last sync state.
 */
export async function loadSyncMetadata(householdId) {
  const snap = await getDocs(
    collection(db, 'households', householdId, 'sync_metadata'),
  );
  return snap.docs.map(d => ({ id: d.id, ...d.data() }));
}

// ── Conflict summary ─────────────────────────────────────────────

/**
 * Count conflicted work and payment entries across the household.
 * Returns { workConflicts: number, paymentConflicts: number }.
 *
 * NOTE: Firestore does not support cross-collection count queries on the
 * Spark plan without collection group indexes. We use the existing
 * collection group indexes (work_entries, payment_entries with household_id).
 */
export async function countConflicts(householdId) {
  const workSnap = await getDocs(
    query(
      collection(db, 'households', householdId, 'work_entries'),
      where('sync_status', '==', 'conflict'),
    ),
  );
  const paySnap = await getDocs(
    query(
      collection(db, 'households', householdId, 'payment_entries'),
      where('sync_status', '==', 'conflict'),
    ),
  );
  return {
    workConflicts:    workSnap.size,
    paymentConflicts: paySnap.size,
    total: workSnap.size + paySnap.size,
  };
}

/**
 * Load all conflicted entries for the conflict list view.
 */
export async function loadConflicts(householdId) {
  const [workSnap, paySnap] = await Promise.all([
    getDocs(query(
      collection(db, 'households', householdId, 'work_entries'),
      where('sync_status', '==', 'conflict'),
    )),
    getDocs(query(
      collection(db, 'households', householdId, 'payment_entries'),
      where('sync_status', '==', 'conflict'),
    )),
  ]);
  return {
    workConflicts: workSnap.docs.map(d => ({ id: d.id, type: 'work', ...d.data() })),
    paymentConflicts: paySnap.docs.map(d => ({ id: d.id, type: 'payment', ...d.data() })),
  };
}

// ── Dashboard summary ────────────────────────────────────────────

/**
 * Build the dashboard summary from all household data.
 * This is the most expensive query (reads all records) — used only
 * on dashboard load.
 *
 * Returns summary stats object.
 */
export async function loadDashboardSummary(householdId) {
  const [workers, workEntries, paymentEntries, syncMeta, conflicts] =
    await Promise.all([
      loadWorkers(householdId),
      loadAllWorkEntries(householdId),
      loadAllPaymentEntries(householdId),
      loadSyncMetadata(householdId),
      countConflicts(householdId),
    ]);

  // Group entries by worker
  const workByWorker    = groupBy(workEntries,    'worker_id');
  const paymentByWorker = groupBy(paymentEntries, 'worker_id');

  // Compute per-worker balances
  let totalOwed = 0;         // sum of positive balances (owed to workers)
  let totalAdvance = 0;      // sum of absolute negative balances (excess paid)
  let unsettledCount = 0;
  let workerDetails = workers.map(w => {
    const we = workByWorker[w.client_id] || [];
    const pe = paymentByWorker[w.client_id] || [];
    const { balance, hasConflicts } = computeBalance(w, we, pe);
    if (balance > 0) { totalOwed += balance; unsettledCount++; }
    if (balance < 0) { totalAdvance += Math.abs(balance); }
    return { ...w, balance, hasConflicts };
  });

  // Most recent sync across all devices
  const lastSyncAt = syncMeta.reduce((latest, m) => {
    const d = toDate(m.last_sync_at);
    if (!d) return latest;
    return (!latest || d > latest) ? d : latest;
  }, null);

  return {
    workerCount: workers.length,
    activeWorkerCount: workers.filter(w => w.is_active).length,
    workEntryCount: workEntries.length,
    paymentEntryCount: paymentEntries.length,
    totalOwedPaisa: totalOwed,
    totalAdvancePaisa: totalAdvance,
    unsettledWorkerCount: unsettledCount,
    conflictCount: conflicts.total,
    lastSyncAt,
    deviceCount: syncMeta.length,
    workerDetails,
  };
}

// ── Utilities ────────────────────────────────────────────────────

/** Group an array of objects by a key field. */
function groupBy(arr, key) {
  return arr.reduce((acc, item) => {
    const k = item[key];
    if (!acc[k]) acc[k] = [];
    acc[k].push(item);
    return acc;
  }, {});
}
