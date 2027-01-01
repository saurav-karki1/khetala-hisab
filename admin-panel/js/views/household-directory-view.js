/**
 * js/views/household-directory-view.js
 * ────────────────────────────────────
 * Global Household Directory for the Developer Admin Panel.
 * Lists all registered households/farms across the entire application.
 */

import {
  loadAllHouseholds,
  formatDate,
} from '../firestore.js';

export async function renderHouseholdDirectory(container, onSelectHousehold) {
  container.innerHTML = '<div class="spinner-wrap"><div class="spinner"></div><p>Loading household directory…</p></div>';

  try {
    const households = await loadAllHouseholds();

    container.innerHTML = `
      <h2 class="section-title">🏡 Registered Households Directory <span class="text-muted text-sm">(${households.length} unique account${households.length === 1 ? '' : 's'})</span></h2>

      <div class="banner info mb-4">
        <span class="banner-icon">🌐</span>
        <div>
          <strong>Global Developer Back-Office:</strong>
          Displaying each registered account once with its primary farm household. Select any household below to inspect
          its workers, work records, payments, balances, conflicts, and device sync watermarks.
        </div>
      </div>

      ${households.length === 0
        ? `<div class="card p-4 text-center">
             <div class="empty-state">
               <div style="font-size: 2.5rem; margin-bottom: 0.5rem;">📱</div>
               <h3>No Cloud Households Found</h3>
               <p class="text-muted">
                 There are currently zero households registered in Cloud Firestore.
               </p>
               <div class="banner warning mt-3" style="text-align: left; max-width: 650px; margin-left: auto; margin-right: auto;">
                 <span class="banner-icon">💡</span>
                 <div>
                   <strong>Next Step: First Mobile Cloud Sync</strong><br>
                   Install the mobile APK on an Android device, sign in with a Google account, and tap <em>Sync Now</em>.
                   The app will automatically link the farm household and push its records here.
                 </div>
               </div>
             </div>
           </div>`
        : `<div class="card">
             <div class="card-body" style="padding:0;">
               <div class="table-wrapper">
                 <table>
                   <thead>
                     <tr>
                       <th>Household / Farm Name</th>
                       <th>Household ID</th>
                       <th>Owner UID</th>
                       <th>Created At</th>
                       <th>Last Updated</th>
                       <th>Action</th>
                     </tr>
                   </thead>
                   <tbody>
                     ${households.map(h => `
                       <tr>
                         <td>
                           <strong>${esc(h.name || 'Unnamed Farm')}</strong>
                         </td>
                         <td class="text-mono text-sm">${esc(h.id)}</td>
                         <td class="text-mono text-xs text-muted">${esc(h.owner_uid || h.ownerUserId || '—')}</td>
                         <td class="text-sm">${formatDate(h.created_at)}</td>
                         <td class="text-sm">${formatDate(h.updated_at)}</td>
                         <td>
                           <button class="btn btn-sm btn-primary btn-inspect" data-household-id="${esc(h.id)}" data-household-name="${esc(h.name || 'Farm')}">
                             Inspect Farm →
                           </button>
                         </td>
                       </tr>
                     `).join('')}
                   </tbody>
                 </table>
               </div>
             </div>
             <div class="card-footer">
               ${households.length} total registered household${households.length === 1 ? '' : 's'}. Click "Inspect Farm" to view detailed accounting ledgers.
             </div>
           </div>`}
    `;

    // Wire up inspect buttons
    container.querySelectorAll('.btn-inspect').forEach(btn => {
      btn.addEventListener('click', () => {
        const hId = btn.dataset.householdId;
        const hName = btn.dataset.householdName;
        onSelectHousehold(hId, hName);
      });
    });

  } catch (err) {
    container.innerHTML = `
      <div class="banner danger">
        <span class="banner-icon">❌</span>
        <div>
          <strong>Failed to load household directory</strong><br>
          <span class="text-sm">${esc(err?.message || String(err))}</span>
        </div>
      </div>
    `;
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
