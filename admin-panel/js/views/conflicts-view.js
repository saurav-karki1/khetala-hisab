/**
 * js/views/conflicts-view.js
 * ──────────────────────────
 * Displays all unresolved sync conflicts across the household.
 * Read-only. Conflicts must be resolved using the Hisab Kitab app.
 */

import { loadConflicts, formatMoney, formatDateOnly } from '../firestore.js';

export async function renderConflicts(container, householdId, navigate) {
  container.innerHTML = '<div class="spinner-wrap"><div class="spinner"></div><p>Loading conflicts…</p></div>';

  try {
    const { workConflicts, paymentConflicts } = await loadConflicts(householdId);
    const total = workConflicts.length + paymentConflicts.length;

    container.innerHTML = `
      <h2 class="section-title">⚡ Sync Conflicts <span class="text-muted text-sm">(${total})</span></h2>

      ${total === 0
        ? `<div class="banner success">
             <span class="banner-icon">✅</span>
             <div><strong>No conflicts.</strong> All records are in sync.</div>
           </div>`
        : `<div class="banner danger">
             <span class="banner-icon">⚡</span>
             <div>
               <strong>${total} conflict${total === 1 ? '' : 's'} require attention.</strong>
               Conflicted records are <strong>excluded from balance calculations</strong>
               until resolved. Resolve them using the Hisab Kitab app →
               <em>Conflicts</em> screen. This panel cannot resolve conflicts.
             </div>
           </div>`}

      ${workConflicts.length > 0 ? `
        <h3 class="section-title">Work Entry Conflicts (${workConflicts.length})</h3>
        <div class="card mb-4">
          <div class="card-body" style="padding:0;">
            <div class="table-wrapper">
              <table>
                <thead>
                  <tr>
                    <th>Date</th>
                    <th>Worker ID (prefix)</th>
                    <th>Earnings</th>
                    <th>Rate (paisa)</th>
                    <th>Status</th>
                    <th>Client ID (prefix)</th>
                  </tr>
                </thead>
                <tbody>
                  ${workConflicts.map(e => `
                    <tr>
                      <td>${esc(e.work_date || '—')}</td>
                      <td class="text-mono">${esc(e.worker_id?.slice(0,8))}…</td>
                      <td class="money-positive">${formatMoney(e.earnings_paisa)}</td>
                      <td class="text-mono">${e.applicable_rate_paisa ?? '—'}</td>
                      <td><span class="badge badge-conflict">conflict</span></td>
                      <td class="text-mono">${esc(e.client_id?.slice(0,12))}…</td>
                    </tr>`).join('')}
                </tbody>
              </table>
            </div>
          </div>
        </div>` : ''}

      ${paymentConflicts.length > 0 ? `
        <h3 class="section-title">Payment Entry Conflicts (${paymentConflicts.length})</h3>
        <div class="card mb-4">
          <div class="card-body" style="padding:0;">
            <div class="table-wrapper">
              <table>
                <thead>
                  <tr>
                    <th>Date</th>
                    <th>Worker ID (prefix)</th>
                    <th>Amount</th>
                    <th>Type</th>
                    <th>Status</th>
                    <th>Client ID (prefix)</th>
                  </tr>
                </thead>
                <tbody>
                  ${paymentConflicts.map(p => `
                    <tr>
                      <td>${esc(p.payment_date || '—')}</td>
                      <td class="text-mono">${esc(p.worker_id?.slice(0,8))}…</td>
                      <td class="money-negative">${formatMoney(p.amount_paisa)}</td>
                      <td>${esc(p.payment_type || '—')}</td>
                      <td><span class="badge badge-conflict">conflict</span></td>
                      <td class="text-mono">${esc(p.client_id?.slice(0,12))}…</td>
                    </tr>`).join('')}
                </tbody>
              </table>
            </div>
          </div>
        </div>` : ''}

      <div class="banner readonly">
        <span class="banner-icon">🔒</span>
        <div>
          <strong>Read-only panel.</strong>
          To resolve conflicts, open the Hisab Kitab app on the phone
          and navigate to <em>Conflicts</em>. The side-by-side resolution UI
          will let you keep the phone version or apply the cloud version.
        </div>
      </div>
    `;
  } catch (err) {
    container.innerHTML = `<div class="banner danger"><span class="banner-icon">❌</span>
      <div><strong>Failed to load conflicts</strong><br>
      <span class="text-sm">${esc(err?.message||String(err))}</span></div></div>`;
  }
}

function esc(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g,'&amp;').replace(/</g,'&lt;')
    .replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}
