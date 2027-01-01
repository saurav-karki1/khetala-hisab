/**
 * js/views/sync-view.js
 * ─────────────────────
 * Sync status and diagnostics view.
 * Read-only. Shows per-device sync metadata from Firestore.
 */

import { loadSyncMetadata, formatDate } from '../firestore.js';

export async function renderSync(container, householdId, navigate) {
  container.innerHTML = '<div class="spinner-wrap"><div class="spinner"></div><p>Loading sync status…</p></div>';

  try {
    const devices = await loadSyncMetadata(householdId);

    const statusIcon = {
      success:        '✅',
      partial:        '⚠️',
      failed:         '❌',
      quota_exceeded: '🔴',
      idle:           '💤',
    };

    container.innerHTML = `
      <h2 class="section-title">🔄 Sync Status</h2>

      <div class="banner info mb-4">
        <span class="banner-icon">ℹ️</span>
        <div>
          Sync metadata is written by each device after completing a sync cycle.
          <code>pending_count</code> reflects the count cached by the app at last sync —
          it may not reflect records entered since then.
          <strong>Pending records on the phone are not visible in this panel.</strong>
        </div>
      </div>

      ${devices.length === 0
        ? `<div class="banner warning">
             <span class="banner-icon">⚠️</span>
             <div>No sync metadata found. The app may not have completed a cloud sync yet,
             or the user may not have signed in to the app.</div>
           </div>`
        : devices.map(d => {
            const icon  = statusIcon[d.last_sync_status] || '❓';
            const isQuota = d.last_sync_status === 'quota_exceeded';
            return `
              <div class="card mb-3">
                <div class="card-header">
                  <span class="card-title">📱 Device: <code>${esc(d.device_id || d.id)}</code></span>
                  <span>${icon} ${esc(d.last_sync_status || '—')}</span>
                </div>
                <div class="card-body">
                  <table style="width:auto;">
                    <tr>
                      <td style="padding:0.25rem 1.5rem 0.25rem 0;color:var(--color-muted);font-size:0.82rem;font-weight:600;">Last Sync</td>
                      <td>${formatDate(d.last_sync_at)}</td>
                    </tr>
                    <tr>
                      <td style="padding:0.25rem 1.5rem 0.25rem 0;color:var(--color-muted);font-size:0.82rem;font-weight:600;">Status</td>
                      <td>${icon} <strong>${esc(d.last_sync_status || '—')}</strong></td>
                    </tr>
                    <tr>
                      <td style="padding:0.25rem 1.5rem 0.25rem 0;color:var(--color-muted);font-size:0.82rem;font-weight:600;">Pending Count (cached)</td>
                      <td>${d.pending_count ?? '—'}</td>
                    </tr>
                    ${d.last_error ? `
                    <tr>
                      <td style="padding:0.25rem 1.5rem 0.25rem 0;color:var(--color-muted);font-size:0.82rem;font-weight:600;">Last Error</td>
                      <td class="text-sm" style="color:var(--color-danger);">${esc(d.last_error)}</td>
                    </tr>` : ''}
                    <tr>
                      <td style="padding:0.25rem 1.5rem 0.25rem 0;color:var(--color-muted);font-size:0.82rem;font-weight:600;">Household</td>
                      <td class="text-mono">${esc(d.household_id || '—')}</td>
                    </tr>
                  </table>
                  ${isQuota ? `
                    <div class="banner danger mt-3" style="margin-bottom:0;">
                      <span class="banner-icon">🔴</span>
                      <div>
                        <strong>Firestore daily quota exceeded.</strong>
                        Sync failed on this device because the free-tier Firestore
                        read/write limit was reached. All records are safely stored locally
                        on the device. Sync will automatically resume the next day when
                        the quota resets. No data is lost.
                      </div>
                    </div>` : ''}
                </div>
              </div>`;
          }).join('')}

      <div class="card mt-3">
        <div class="card-header"><span class="card-title">📌 Free-Tier Firestore Limits</span></div>
        <div class="card-body">
          <table>
            <thead><tr><th>Resource</th><th>Free Limit (Daily)</th></tr></thead>
            <tbody>
              <tr><td>Document reads</td><td>50,000 / day</td></tr>
              <tr><td>Document writes</td><td>20,000 / day</td></tr>
              <tr><td>Document deletes</td><td>20,000 / day</td></tr>
              <tr><td>Stored data</td><td>1 GiB</td></tr>
              <tr><td>Network egress</td><td>10 GiB / month</td></tr>
            </tbody>
          </table>
          <p class="text-xs text-muted mt-2">
            For this household's scale (dozens of workers, tens of records/day),
            these limits will not be approached. If quota is exceeded, the app
            detects it, queues records locally, and retries the next day.
          </p>
        </div>
      </div>
    `;
  } catch (err) {
    container.innerHTML = `<div class="banner danger"><span class="banner-icon">❌</span>
      <div><strong>Failed to load sync status</strong><br>
      <span class="text-sm">${esc(err?.message||String(err))}</span></div></div>`;
  }
}

function esc(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g,'&amp;').replace(/</g,'&lt;')
    .replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}
