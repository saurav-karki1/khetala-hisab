/**
 * js/views/dashboard-view.js
 * ──────────────────────────
 * Dashboard summary view for the Hisab Kitab Admin Panel.
 * Read-only. Displays household stats, balance summary, and sync status.
 */

import {
  loadDashboardSummary,
  formatMoney,
  classifyBalance,
  formatDate,
} from '../firestore.js';

export async function renderDashboard(container, householdId, navigate) {
  try {
    const s = await loadDashboardSummary(householdId);
    const { css: balCss } = classifyBalance(s.totalOwedPaisa);

    container.innerHTML = `
      <h2 class="section-title">📊 Overview</h2>

      ${s.conflictCount > 0 ? `
        <div class="banner danger">
          <span class="banner-icon">⚡</span>
          <div>
            <strong>${s.conflictCount} unresolved sync conflict${s.conflictCount === 1 ? '' : 's'}.</strong>
            Conflicted records are excluded from balance calculations and
            flagged on worker accounts. Resolve them using the Hisab Kitab
            app → Conflicts screen.
          </div>
        </div>` : ''}

      <div class="stats-grid">
        <div class="stat-card">
          <div class="stat-label">Total Workers</div>
          <div class="stat-value">${s.workerCount}</div>
          <div class="stat-sub">${s.activeWorkerCount} active</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Work Records</div>
          <div class="stat-value">${s.workEntryCount.toLocaleString()}</div>
          <div class="stat-sub">cloud-synced</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Payment Records</div>
          <div class="stat-value">${s.paymentEntryCount.toLocaleString()}</div>
          <div class="stat-sub">cloud-synced</div>
        </div>
        <div class="stat-card ${s.conflictCount > 0 ? 'danger' : ''}">
          <div class="stat-label">Unresolved Conflicts</div>
          <div class="stat-value">${s.conflictCount}</div>
          <div class="stat-sub">${s.conflictCount === 0 ? 'All clear' : 'Require attention'}</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Last Sync</div>
          <div class="stat-value" style="font-size:1rem;">
            ${s.lastSyncAt ? formatDate(s.lastSyncAt) : '—'}
          </div>
          <div class="stat-sub">${s.deviceCount} device${s.deviceCount !== 1 ? 's' : ''} registered</div>
        </div>
        <div class="stat-card ${s.unsettledWorkerCount > 0 ? 'warning' : 'success'}">
          <div class="stat-label">Unsettled Workers</div>
          <div class="stat-value">${s.unsettledWorkerCount}</div>
          <div class="stat-sub">balance owed to workers</div>
        </div>
      </div>

      <h3 class="section-title mt-4">💰 Balance Summary (Cloud-Synced)</h3>
      <div class="banner warning">
        <span class="banner-icon">⚠️</span>
        <div>
          Balances below reflect <strong>cloud-synced records only</strong>.
          Any records entered on the phone but not yet synced to Firestore
          are not included. Use the Hisab Kitab app for authoritative balances.
        </div>
      </div>

      <div class="stats-grid">
        <div class="stat-card warning">
          <div class="stat-label">Total Owed to Workers</div>
          <div class="stat-value" style="font-size:1.2rem;">${formatMoney(s.totalOwedPaisa)}</div>
          <div class="stat-sub">sum of positive balances</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Total Advance Paid</div>
          <div class="stat-value" style="font-size:1.2rem;">${formatMoney(s.totalAdvancePaisa)}</div>
          <div class="stat-sub">sum of negative balances (abs)</div>
        </div>
      </div>

      <h3 class="section-title mt-4">👷 Workers — Balance Summary</h3>
      <div class="card">
        <div class="card-body" style="padding:0;">
          <div class="table-wrapper">
            <table>
              <thead>
                <tr>
                  <th>Worker</th>
                  <th>Status</th>
                  <th>Balance (cloud)</th>
                  <th>Classification</th>
                  <th>Conflicts</th>
                </tr>
              </thead>
              <tbody>
                ${s.workerDetails.length === 0
                  ? `<tr><td colspan="5" style="text-align:center;color:var(--color-muted);padding:2rem;">
                       No workers found in Firestore. Have any records been synced from the phone?
                     </td></tr>`
                  : s.workerDetails.map(w => {
                      const { css, label } = classifyBalance(w.balance);
                      return `
                        <tr>
                          <td>
                            <strong>${esc(w.name)}</strong>
                            ${w.address ? `<br><span class="text-xs text-muted">${esc(w.address)}</span>` : ''}
                          </td>
                          <td>
                            <span class="badge ${w.is_active ? 'badge-active' : 'badge-voided'}">
                              ${w.is_active ? 'Active' : 'Inactive'}
                            </span>
                          </td>
                          <td class="${css}">${formatMoney(w.balance)}</td>
                          <td class="text-sm text-muted">${label}</td>
                          <td>
                            ${w.hasConflicts
                              ? '<span class="badge badge-conflict">⚡ Conflicts</span>'
                              : '<span class="text-muted text-xs">—</span>'}
                          </td>
                        </tr>`;
                    }).join('')}
              </tbody>
            </table>
          </div>
        </div>
        <div class="card-footer">
          Balance formula: <code>opening_balance + Σ(active earnings) − Σ(active payments)</code>
          · Voided and conflicted records excluded.
        </div>
      </div>
    `;
  } catch (err) {
    renderError(container, 'Failed to load dashboard', err);
  }
}

function esc(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function renderError(container, title, err) {
  container.innerHTML = `
    <div class="banner danger">
      <span class="banner-icon">❌</span>
      <div>
        <strong>${title}</strong><br>
        <span class="text-sm">${esc(err?.message || String(err))}</span><br>
        <span class="text-xs text-muted">Check browser console for details.</span>
      </div>
    </div>`;
}
