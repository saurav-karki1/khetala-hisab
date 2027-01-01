/**
 * js/views/work-types-view.js
 * ───────────────────────────
 * Work types list view. Read-only.
 */

import { loadWorkTypes, formatMoney } from '../firestore.js';

export async function renderWorkTypes(container, householdId, navigate) {
  container.innerHTML = '<div class="spinner-wrap"><div class="spinner"></div><p>Loading work types…</p></div>';

  try {
    const types = await loadWorkTypes(householdId);

    container.innerHTML = `
      <h2 class="section-title">🌿 Work Types <span class="text-muted text-sm">(${types.length})</span></h2>

      <div class="banner info mb-4">
        <span class="banner-icon">ℹ️</span>
        <div>
          Default rates shown are the <strong>current configured rates</strong> in Firestore.
          Rates captured on individual work entries at creation time are
          stored immutably in <code>applicable_rate_paisa</code> on each <code>WorkEntry</code>
          — they never change even if the default rate here changes.
        </div>
      </div>

      <div class="card">
        <div class="card-body" style="padding:0;">
          <div class="table-wrapper">
            <table>
              <thead>
                <tr>
                  <th>Name (EN)</th>
                  <th>Name (NE)</th>
                  <th>Default Rate</th>
                  <th>Unit (EN)</th>
                  <th>Unit (NE)</th>
                  <th>Status</th>
                  <th>Sync</th>
                </tr>
              </thead>
              <tbody>
                ${types.length === 0
                  ? `<tr><td colspan="7" style="text-align:center;color:var(--color-muted);padding:2rem;">No work types synced.</td></tr>`
                  : types.map(t => `
                    <tr>
                      <td><strong>${esc(t.name_en)}</strong></td>
                      <td>${esc(t.name_ne)}</td>
                      <td class="money-positive">${formatMoney(t.default_rate_paisa)}</td>
                      <td>${esc(t.unit_label_en)}</td>
                      <td>${esc(t.unit_label_ne)}</td>
                      <td>
                        <span class="badge ${t.is_active ? 'badge-active' : 'badge-voided'}">
                          ${t.is_active ? 'Active' : 'Inactive'}
                        </span>
                      </td>
                      <td>
                        <span class="badge ${syncBadgeClass(t.sync_status)}">${esc(t.sync_status)}</span>
                      </td>
                    </tr>`).join('')}
              </tbody>
            </table>
          </div>
        </div>
      </div>
    `;
  } catch (err) {
    container.innerHTML = errorBanner('Failed to load work types', err);
  }
}

function syncBadgeClass(s) {
  if (s === 'synced')   return 'badge-synced';
  if (s === 'pending')  return 'badge-pending';
  if (s === 'conflict') return 'badge-conflict';
  return '';
}

function esc(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g,'&amp;').replace(/</g,'&lt;')
    .replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}

function errorBanner(title, err) {
  return `<div class="banner danger"><span class="banner-icon">❌</span>
    <div><strong>${esc(title)}</strong><br>
    <span class="text-sm">${esc(err?.message||String(err))}</span></div></div>`;
}
