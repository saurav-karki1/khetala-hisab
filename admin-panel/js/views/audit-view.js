/**
 * js/views/audit-view.js
 * ──────────────────────
 * Paginated audit event log viewer.
 * Read-only. Displays append-only audit events from Firestore.
 */

import { loadAuditEvents, formatDate } from '../firestore.js';

const PAGE_SIZE = 50;

export async function renderAudit(container, householdId, navigate) {
  let currentLastDoc = null;
  let currentPage    = 1;
  let filterAction   = '';
  let filterEntity   = '';

  async function load(resetPagination = false) {
    if (resetPagination) {
      currentLastDoc = null;
      currentPage    = 1;
    }

    container.querySelector('#audit-table-body').innerHTML =
      '<tr><td colspan="6"><div class="spinner-wrap" style="padding:1rem;"><div class="spinner"></div></div></td></tr>';

    try {
      const result = await loadAuditEvents(householdId, {
        pageSize:     PAGE_SIZE,
        lastDoc:      currentLastDoc,
        filterAction: filterAction,
        filterEntity: filterEntity,
      });

      const tbody = container.querySelector('#audit-table-body');
      if (result.events.length === 0) {
        tbody.innerHTML = `<tr><td colspan="6" style="text-align:center;color:var(--color-muted);padding:2rem;">
          No audit events found${filterAction || filterEntity ? ' for these filters' : ''}.
        </td></tr>`;
      } else {
        tbody.innerHTML = result.events.map(e => `
          <tr>
            <td class="text-sm">${formatDate(e.timestamp)}</td>
            <td><span class="badge badge-active">${esc(e.action)}</span></td>
            <td class="text-sm">${esc(e.entity_type)}</td>
            <td class="text-mono text-xs">${esc(e.entity_id?.slice(0,12))}…</td>
            <td class="text-mono text-xs">${esc(e.performed_by?.slice(0,12))}…</td>
            <td class="text-xs text-muted">
              ${e.before_snapshot
                ? `<details><summary>Before</summary>
                   <pre style="font-size:0.65rem;overflow:auto;max-width:300px;">${esc(JSON.stringify(e.before_snapshot, null, 2))}</pre>
                   </details>` : '—'}
            </td>
          </tr>`).join('');
      }

      // Pagination controls
      const prevBtn = container.querySelector('#audit-prev');
      const nextBtn = container.querySelector('#audit-next');
      const pageNum = container.querySelector('#audit-page-num');

      if (prevBtn) prevBtn.disabled = currentPage <= 1;
      if (nextBtn) nextBtn.disabled = !result.hasMore;
      if (pageNum) pageNum.textContent = `Page ${currentPage}`;

      // Store cursor for next page
      if (result.hasMore) {
        currentLastDoc = result.lastDoc;
      }
    } catch (err) {
      container.querySelector('#audit-table-body').innerHTML =
        `<tr><td colspan="6" class="text-sm" style="color:var(--color-danger);padding:1rem;">
          Error: ${esc(err?.message || String(err))}
         </td></tr>`;
    }
  }

  // Initial render with filter controls
  container.innerHTML = `
    <h2 class="section-title">📋 Audit Log</h2>

    <div class="banner info mb-4">
      <span class="banner-icon">ℹ️</span>
      <div>
        The audit log is <strong>append-only</strong> — events are never deleted or modified.
        It records all CREATE, VOID, CORRECT, IMPORT_RESTORE, SYNC_CONFLICT, and
        CLOUD_RECOVERY actions on financial records.
        Showing the most recent ${PAGE_SIZE} events per page.
      </div>
    </div>

    <div class="search-bar mb-3">
      <select id="filter-action">
        <option value="">All Actions</option>
        <option value="create">create</option>
        <option value="void">void</option>
        <option value="correct">correct</option>
        <option value="import_restore">import_restore</option>
        <option value="sync_conflict">sync_conflict</option>
        <option value="cloud_recovery">cloud_recovery</option>
      </select>
      <select id="filter-entity">
        <option value="">All Entity Types</option>
        <option value="WorkEntry">WorkEntry</option>
        <option value="PaymentEntry">PaymentEntry</option>
        <option value="Worker">Worker</option>
        <option value="WorkType">WorkType</option>
        <option value="Household">Household</option>
      </select>
      <button class="btn btn-secondary" id="btn-audit-filter">Filter</button>
      <button class="btn btn-secondary" id="btn-audit-clear">Clear</button>
    </div>

    <div class="card">
      <div class="card-body" style="padding:0;">
        <div class="table-wrapper">
          <table>
            <thead>
              <tr>
                <th>Timestamp</th>
                <th>Action</th>
                <th>Entity Type</th>
                <th>Entity ID (prefix)</th>
                <th>Performed By (prefix)</th>
                <th>Before Snapshot</th>
              </tr>
            </thead>
            <tbody id="audit-table-body">
              <tr><td colspan="6">
                <div class="spinner-wrap" style="padding:1rem;">
                  <div class="spinner"></div>
                </div>
              </td></tr>
            </tbody>
          </table>
        </div>
      </div>
      <div class="card-footer">
        <div class="pagination">
          <button class="btn btn-sm btn-secondary" id="audit-prev" disabled>← Prev</button>
          <span id="audit-page-num">Page 1</span>
          <button class="btn btn-sm btn-secondary" id="audit-next" disabled>Next →</button>
        </div>
      </div>
    </div>
  `;

  // Wire up filters
  container.querySelector('#btn-audit-filter').addEventListener('click', () => {
    filterAction = container.querySelector('#filter-action').value;
    filterEntity = container.querySelector('#filter-entity').value;
    load(true);
  });

  container.querySelector('#btn-audit-clear').addEventListener('click', () => {
    filterAction = '';
    filterEntity = '';
    container.querySelector('#filter-action').value = '';
    container.querySelector('#filter-entity').value = '';
    load(true);
  });

  container.querySelector('#audit-next').addEventListener('click', () => {
    currentPage++;
    load(false);
  });

  container.querySelector('#audit-prev').addEventListener('click', () => {
    // Firestore cursor-based pagination doesn't support "previous page" easily
    // without storing all cursors. For simplicity, reset to page 1.
    currentPage = 1;
    currentLastDoc = null;
    load(false);
  });

  // Initial load
  load(true);
}

function esc(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g,'&amp;').replace(/</g,'&lt;')
    .replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}
