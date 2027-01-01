/**
 * js/views/workers-view.js
 * ────────────────────────
 * Workers list and worker detail view.
 * Read-only. Displays synced worker profiles, ledger entries, and balances.
 */

import {
  loadWorkers,
  loadWorker,
  loadWorkEntries,
  loadPaymentEntries,
  loadWorkTypes,
  computeBalance,
  formatMoney,
  classifyBalance,
  formatDateOnly,
} from '../firestore.js';

export async function renderWorkers(container, householdId, navigate) {
  container.innerHTML = '<div class="spinner-wrap"><div class="spinner"></div><p>Loading workers…</p></div>';

  try {
    const workers = await loadWorkers(householdId);

    let searchTerm = '';

    function renderList() {
      const filtered = workers.filter(w =>
        w.name?.toLowerCase().includes(searchTerm.toLowerCase())
      );

      const tableRows = filtered.length === 0
        ? `<tr><td colspan="6" style="text-align:center;color:var(--color-muted);padding:2rem;">
             No workers found${searchTerm ? ` matching "${esc(searchTerm)}"` : ''}.
           </td></tr>`
        : filtered.map(w => `
            <tr style="cursor:pointer;" data-worker-id="${esc(w.id)}" class="worker-row">
              <td><strong>${esc(w.name)}</strong></td>
              <td class="text-sm text-muted">${esc(w.phone || '—')}</td>
              <td>
                <span class="badge ${w.is_active ? 'badge-active' : 'badge-voided'}">
                  ${w.is_active ? 'Active' : 'Inactive'}
                </span>
              </td>
              <td>
                <span class="badge ${syncBadgeClass(w.sync_status)}">${esc(w.sync_status || '—')}</span>
              </td>
              <td class="text-sm text-muted">${esc(w.id?.slice(0, 12))}…</td>
              <td>
                <button class="btn btn-sm btn-secondary" data-worker-id="${esc(w.id)}">
                  View →
                </button>
              </td>
            </tr>`).join('');

      container.innerHTML = `
        <h2 class="section-title">👷 Workers <span class="text-muted text-sm">(${workers.length} total)</span></h2>

        <div class="banner warning">
          <span class="banner-icon">⚠️</span>
          <div>
            <strong>Cloud-synced records only.</strong>
            Workers and entries created offline but not yet synced are not shown.
            Balances shown here may differ from the phone's local balance.
          </div>
        </div>

        <div class="search-bar">
          <input type="search" id="worker-search" placeholder="Search workers by name…"
                 value="${esc(searchTerm)}" autocomplete="off">
        </div>

        <div class="card">
          <div class="card-body" style="padding:0;">
            <div class="table-wrapper">
              <table id="workers-table">
                <thead>
                  <tr>
                    <th>Name</th>
                    <th>Phone</th>
                    <th>Status</th>
                    <th>Sync</th>
                    <th>Client ID (prefix)</th>
                    <th></th>
                  </tr>
                </thead>
                <tbody>${tableRows}</tbody>
              </table>
            </div>
          </div>
          <div class="card-footer">
            ${filtered.length} of ${workers.length} workers shown.
          </div>
        </div>
      `;

      // Search
      document.getElementById('worker-search').addEventListener('input', e => {
        searchTerm = e.target.value;
        renderList();
      });

      // Click to view worker detail
      container.querySelectorAll('[data-worker-id]').forEach(el => {
        el.addEventListener('click', () => {
          const wId = el.dataset.workerId;
          renderWorkerDetail(container, householdId, wId, navigate);
        });
      });
    }

    renderList();
  } catch (err) {
    renderError(container, 'Failed to load workers', err);
  }
}

async function renderWorkerDetail(container, householdId, workerId, navigate) {
  container.innerHTML = '<div class="spinner-wrap"><div class="spinner"></div><p>Loading worker record…</p></div>';

  try {
    const [worker, workEntries, paymentEntries] = await Promise.all([
      loadWorker(householdId, workerId),
      loadWorkEntries(householdId, workerId),
      loadPaymentEntries(householdId, workerId),
    ]);

    if (!worker) {
      container.innerHTML = `<div class="banner danger"><span class="banner-icon">❌</span>
        <div>Worker not found: <code>${esc(workerId)}</code></div></div>`;
      return;
    }

    const { balance, hasConflicts } = computeBalance(worker, workEntries, paymentEntries);
    const { css: balCss, label: balLabel } = classifyBalance(balance);

    const openingPaisa = worker.opening_balance_paisa ?? 0;
    const totalEarnings = workEntries
      .filter(e => e.status === 'active' && e.sync_status !== 'conflict')
      .reduce((s, e) => s + (e.earnings_paisa ?? 0), 0);
    const totalPayments = paymentEntries
      .filter(p => p.status === 'active' && p.sync_status !== 'conflict')
      .reduce((s, p) => s + (p.amount_paisa ?? 0), 0);

    container.innerHTML = `
      <div class="mb-3">
        <button class="btn btn-secondary btn-sm" id="btn-back-to-workers">← Back to Workers</button>
      </div>

      <h2 class="section-title">👷 ${esc(worker.name)}</h2>

      ${hasConflicts ? `
        <div class="banner danger">
          <span class="banner-icon">⚡</span>
          <div>
            <strong>Sync conflicts detected.</strong>
            Conflicted records are excluded from the balance below.
            Resolve conflicts using the Hisab Kitab app → Conflicts screen.
          </div>
        </div>` : ''}

      <div class="banner warning">
        <span class="banner-icon">⚠️</span>
        <div>
          <strong>Cloud-synced records only.</strong>
          Balance and ledger entries reflect data synced to Firestore.
          Unsynchronized phone records are not visible here.
        </div>
      </div>

      <!-- Worker meta -->
      <div class="card mb-4">
        <div class="card-header"><span class="card-title">📋 Worker Details</span></div>
        <div class="card-body">
          <table style="width:auto;">
            <tr><td style="padding:0.3rem 1rem 0.3rem 0;font-weight:600;color:var(--color-muted);font-size:0.82rem;">Name</td>
                <td>${esc(worker.name)}</td></tr>
            ${worker.phone ? `<tr><td style="padding:0.3rem 1rem 0.3rem 0;font-weight:600;color:var(--color-muted);font-size:0.82rem;">Phone</td>
                <td>${esc(worker.phone)}</td></tr>` : ''}
            ${worker.address ? `<tr><td style="padding:0.3rem 1rem 0.3rem 0;font-weight:600;color:var(--color-muted);font-size:0.82rem;">Address</td>
                <td>${esc(worker.address)}</td></tr>` : ''}
            <tr><td style="padding:0.3rem 1rem 0.3rem 0;font-weight:600;color:var(--color-muted);font-size:0.82rem;">Status</td>
                <td><span class="badge ${worker.is_active ? 'badge-active' : 'badge-voided'}">${worker.is_active ? 'Active' : 'Inactive'}</span></td></tr>
            <tr><td style="padding:0.3rem 1rem 0.3rem 0;font-weight:600;color:var(--color-muted);font-size:0.82rem;">Opening Balance</td>
                <td>${formatMoney(openingPaisa)}</td></tr>
            <tr><td style="padding:0.3rem 1rem 0.3rem 0;font-weight:600;color:var(--color-muted);font-size:0.82rem;">Sync Status</td>
                <td><span class="badge ${syncBadgeClass(worker.sync_status)}">${esc(worker.sync_status)}</span></td></tr>
            <tr><td style="padding:0.3rem 1rem 0.3rem 0;font-weight:600;color:var(--color-muted);font-size:0.82rem;">Client ID</td>
                <td class="text-mono">${esc(worker.client_id)}</td></tr>
          </table>
        </div>
      </div>

      <!-- Balance summary -->
      <div class="card mb-4">
        <div class="card-header"><span class="card-title">💰 Balance Summary</span></div>
        <div class="card-body">
          <table style="width:auto;">
            <tr>
              <td style="padding:0.3rem 1.5rem 0.3rem 0;">Opening Balance</td>
              <td><strong>${formatMoney(openingPaisa)}</strong></td>
            </tr>
            <tr>
              <td style="padding:0.3rem 1.5rem 0.3rem 0;">+ Active Earnings</td>
              <td><strong class="money-positive">${formatMoney(totalEarnings)}</strong></td>
            </tr>
            <tr>
              <td style="padding:0.3rem 1.5rem 0.3rem 0;">− Active Payments</td>
              <td><strong class="money-negative">${formatMoney(totalPayments)}</strong></td>
            </tr>
            <tr style="border-top:2px solid var(--color-border);">
              <td style="padding:0.5rem 1.5rem 0.3rem 0;font-weight:700;">= Net Balance</td>
              <td><strong class="${balCss}" style="font-size:1.1rem;">${formatMoney(balance)}</strong>
                  <span class="text-muted text-sm ml">(${balLabel})</span></td>
            </tr>
          </table>
          <p class="text-xs text-muted mt-2">Voided and conflicted records excluded. Cloud-synced data only.</p>
        </div>
      </div>

      <!-- Work entries ledger -->
      <h3 class="section-title">📅 Work Entries (${workEntries.length})</h3>
      <div class="card mb-4">
        <div class="card-body" style="padding:0;">
          <div class="table-wrapper">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Work Type</th>
                  <th>Amount</th>
                  <th>Rate (paisa)</th>
                  <th>Earnings</th>
                  <th>Status</th>
                  <th>Sync</th>
                </tr>
              </thead>
              <tbody>
                ${workEntries.length === 0
                  ? `<tr><td colspan="7" style="text-align:center;color:var(--color-muted);padding:1.5rem;">No work entries synced.</td></tr>`
                  : workEntries.map(e => `
                    <tr class="${e.status === 'voided' ? 'text-muted' : ''}">
                      <td>${esc(e.work_date || '—')}</td>
                      <td class="text-sm">${esc(e.work_type_id?.slice(0,8))}…</td>
                      <td>${esc(e.work_amount || '—')}</td>
                      <td class="text-mono">${e.applicable_rate_paisa ?? '—'}</td>
                      <td class="${e.status === 'active' ? 'money-positive' : 'money-zero'}">
                        ${formatMoney(e.earnings_paisa)}
                      </td>
                      <td><span class="badge ${e.status === 'active' ? 'badge-active' : 'badge-voided'}">${esc(e.status)}</span></td>
                      <td><span class="badge ${syncBadgeClass(e.sync_status)}">${esc(e.sync_status)}</span></td>
                    </tr>`).join('')}
              </tbody>
            </table>
          </div>
        </div>
        <div class="card-footer">
          <code>earnings_paisa</code> and <code>applicable_rate_paisa</code>
          are immutable — captured at entry creation, never recomputed.
        </div>
      </div>

      <!-- Payment entries ledger -->
      <h3 class="section-title">💸 Payment Entries (${paymentEntries.length})</h3>
      <div class="card mb-4">
        <div class="card-body" style="padding:0;">
          <div class="table-wrapper">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Type</th>
                  <th>Amount</th>
                  <th>Notes</th>
                  <th>Status</th>
                  <th>Sync</th>
                </tr>
              </thead>
              <tbody>
                ${paymentEntries.length === 0
                  ? `<tr><td colspan="6" style="text-align:center;color:var(--color-muted);padding:1.5rem;">No payment entries synced.</td></tr>`
                  : paymentEntries.map(p => `
                    <tr class="${p.status === 'voided' ? 'text-muted' : ''}">
                      <td>${esc(p.payment_date || '—')}</td>
                      <td class="text-sm">${esc(p.payment_type || '—')}</td>
                      <td class="${p.status === 'active' ? 'money-negative' : 'money-zero'}">
                        ${formatMoney(p.amount_paisa)}
                      </td>
                      <td class="text-sm">${esc(p.notes || '—')}</td>
                      <td><span class="badge ${p.status === 'active' ? 'badge-active' : 'badge-voided'}">${esc(p.status)}</span></td>
                      <td><span class="badge ${syncBadgeClass(p.sync_status)}">${esc(p.sync_status)}</span></td>
                    </tr>`).join('')}
              </tbody>
            </table>
          </div>
        </div>
      </div>
    `;

    document.getElementById('btn-back-to-workers')
      .addEventListener('click', () => renderWorkers(container, householdId, navigate));

  } catch (err) {
    renderError(container, 'Failed to load worker details', err);
  }
}

function syncBadgeClass(status) {
  if (status === 'synced')   return 'badge-synced';
  if (status === 'pending')  return 'badge-pending';
  if (status === 'conflict') return 'badge-conflict';
  return '';
}

function esc(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g, '&amp;').replace(/</g, '&lt;')
    .replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}

function renderError(container, title, err) {
  container.innerHTML = `<div class="banner danger"><span class="banner-icon">❌</span>
    <div><strong>${esc(title)}</strong><br>
    <span class="text-sm">${esc(err?.message || String(err))}</span></div></div>`;
}
