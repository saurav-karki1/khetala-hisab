/**
 * js/views/backup-view.js
 * ───────────────────────
 * Backup & Export view.
 *
 * Features:
 *  1. Download all cloud-synced records as a structured JSON file
 *     matching the Flutter app's BackupPayload format (schema_version 1).
 *     Checksum computed via Web Crypto API (SHA-256).
 *  2. Integrity check: upload a backup JSON file, verify its SHA-256
 *     checksum against the embedded checksum in the file.
 *
 * IMPORTANT LIMITATIONS (clearly disclosed to the user):
 *  • Export contains CLOUD-SYNCED records only. Records still pending on
 *    the phone's local SQLite are NOT included.
 *  • This export supplements the in-app backup — it does NOT replace it.
 *  • The in-app backup (Settings → Export) reads directly from local SQLite
 *    and is the most complete backup. Use both.
 *  • Recovery from this export uses the Flutter app's import workflow
 *    (Settings → Import / Restore from Backup).
 *  • Unsynchronized local records on the phone cannot be recovered via this
 *    export. Those records are only available through the in-app export.
 *    A future mobile export-based recovery workflow could complement this.
 */

import {
  loadWorkers,
  loadAllWorkEntries,
  loadAllPaymentEntries,
  loadAllRateOverrides,
  loadWorkTypes,
  loadAllAuditEvents,
} from '../firestore.js';

// ── Checksum helpers (Web Crypto API) ────────────────────────────

/**
 * Compute SHA-256 of a UTF-8 string.
 * Uses the browser's built-in SubtleCrypto — no external library required.
 * Returns lowercase hex string, prefixed with "sha256:".
 */
async function computeSha256(text) {
  const encoder = new TextEncoder();
  const data    = encoder.encode(text);
  const buffer  = await crypto.subtle.digest('SHA-256', data);
  const hex     = Array.from(new Uint8Array(buffer))
    .map(b => b.toString(16).padStart(2, '0'))
    .join('');
  return `sha256:${hex}`;
}

/**
 * Produce the canonical JSON string of the records object.
 * Must match BackupSerializer.computePayloadChecksum in the Flutter app:
 *   sha256 of canonical UTF-8 JSON of the `records` object only.
 */
function canonicalRecordsJson(records) {
  return JSON.stringify(records);
}

// ── Download export ───────────────────────────────────────────────

async function downloadExport(householdId, statusEl) {
  statusEl.className = 'banner info';
  statusEl.innerHTML = '<span class="banner-icon">⏳</span><div>Loading all records from Firestore… this may take a moment.</div>';
  statusEl.style.display = 'flex';

  try {
    const [workers, workTypes, rateOverrides, workEntries, paymentEntries, auditEvents] =
      await Promise.all([
        loadWorkers(householdId),
        loadWorkTypes(householdId),
        loadAllRateOverrides(householdId),
        loadAllWorkEntries(householdId),
        loadAllPaymentEntries(householdId),
        loadAllAuditEvents(householdId),
      ]);

    const totalRecords =
      workers.length + workTypes.length + rateOverrides.length +
      workEntries.length + paymentEntries.length + auditEvents.length;

    statusEl.innerHTML = `<span class="banner-icon">⏳</span><div>Computing checksum for ${totalRecords} records…</div>`;

    const records = {
      workers,
      work_types:            workTypes,
      worker_rate_overrides: rateOverrides,
      work_entries:          workEntries,
      payment_entries:       paymentEntries,
      audit_events:          auditEvents,
    };

    const checksum = await computeSha256(canonicalRecordsJson(records));

    const payload = {
      schema_version: 1,
      exported_at:    new Date().toISOString(),
      household_id:   householdId,
      export_source:  'admin-panel-cloud-export',
      checksum,
      records,
    };

    const json     = JSON.stringify(payload, null, 2);
    const blob     = new Blob([json], { type: 'application/json' });
    const url      = URL.createObjectURL(blob);
    const dateStr  = new Date().toISOString().slice(0, 10);
    const filename = `hisab-kitab-cloud-export-${dateStr}.json`;

    const a = document.createElement('a');
    a.href     = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);

    statusEl.className = 'banner success';
    statusEl.innerHTML = `
      <span class="banner-icon">✅</span>
      <div>
        <strong>Export complete.</strong>
        Downloaded <code>${esc(filename)}</code><br>
        ${totalRecords} records · checksum: <code class="text-xs">${esc(checksum)}</code><br>
        <span class="text-xs">
          ⚠️ This export contains <strong>cloud-synced records only</strong>.
          Records pending on the phone are not included.
          Keep this file in a secure location (Google Drive, USB, etc.).
        </span>
      </div>`;
  } catch (err) {
    statusEl.className = 'banner danger';
    statusEl.innerHTML = `<span class="banner-icon">❌</span>
      <div><strong>Export failed.</strong><br>
      <span class="text-sm">${esc(err?.message || String(err))}</span></div>`;
  }
}

// ── Integrity check ───────────────────────────────────────────────

async function verifyBackupFile(file, resultEl) {
  resultEl.style.display = 'flex';
  resultEl.className = 'banner info';
  resultEl.innerHTML = '<span class="banner-icon">⏳</span><div>Reading file…</div>';

  try {
    const text = await file.text();
    let payload;

    try {
      payload = JSON.parse(text);
    } catch {
      resultEl.className = 'banner danger';
      resultEl.innerHTML = '<span class="banner-icon">❌</span><div><strong>INVALID JSON.</strong> The file is not valid JSON.</div>';
      return;
    }

    if (!payload.checksum || !payload.records) {
      resultEl.className = 'banner danger';
      resultEl.innerHTML = `<span class="banner-icon">❌</span>
        <div><strong>INVALID FORMAT.</strong>
        File is missing required fields (<code>checksum</code> or <code>records</code>).
        This file was not generated by Hisab Kitab backup tools.</div>`;
      return;
    }

    const embeddedChecksum = payload.checksum;
    const recomputed = await computeSha256(canonicalRecordsJson(payload.records));

    if (recomputed === embeddedChecksum) {
      const totalRecords = Object.values(payload.records)
        .reduce((s, arr) => s + (Array.isArray(arr) ? arr.length : 0), 0);

      resultEl.className = 'banner success';
      resultEl.innerHTML = `
        <span class="banner-icon">✅</span>
        <div>
          <strong>VERIFIED — Checksum matches.</strong><br>
          File: <code>${esc(file.name)}</code><br>
          Schema version: ${payload.schema_version ?? '—'} ·
          Exported: ${payload.exported_at ?? '—'} ·
          Records: ${totalRecords}<br>
          Checksum: <code class="text-xs">${esc(embeddedChecksum)}</code>
        </div>`;
    } else {
      resultEl.className = 'banner danger';
      resultEl.innerHTML = `
        <span class="banner-icon">❌</span>
        <div>
          <strong>CHECKSUM MISMATCH — File may be corrupted or tampered.</strong><br>
          Do not use this file for recovery.<br>
          Embedded:   <code class="text-xs">${esc(embeddedChecksum)}</code><br>
          Recomputed: <code class="text-xs">${esc(recomputed)}</code>
        </div>`;
    }
  } catch (err) {
    resultEl.className = 'banner danger';
    resultEl.innerHTML = `<span class="banner-icon">❌</span>
      <div><strong>Verification error.</strong><br>
      <span class="text-sm">${esc(err?.message || String(err))}</span></div>`;
  }
}

// ── View renderer ─────────────────────────────────────────────────

export function renderBackup(container, householdId, navigate) {
  container.innerHTML = `
    <h2 class="section-title">💾 Backup &amp; Export</h2>

    <!-- Limitation disclosure -->
    <div class="banner warning mb-4">
      <span class="banner-icon">⚠️</span>
      <div>
        <strong>Cloud-synced records only.</strong>
        This export reads directly from Firestore and contains only records
        that have been synced from the phone. Records that are still pending
        on the phone's local SQLite database are <strong>not included</strong>.<br><br>
        <strong>Use both backup methods:</strong>
        <ol style="margin-top:0.4rem;padding-left:1.25rem;line-height:1.8;">
          <li><strong>In-app backup (recommended primary)</strong> — Hisab Kitab app →
              Settings → Export / Backup Data. Reads local SQLite directly.
              Includes all records (pending + synced).</li>
          <li><strong>Panel cloud export (supplementary)</strong> — this page.
              Useful when the phone is unavailable; captures what Firestore has.</li>
        </ol>
        Recovery from either export uses the Flutter app's import workflow
        (Settings → Import / Restore from Backup).
        <strong>Unsynchronized phone records can only be recovered via the in-app export.</strong>
      </div>
    </div>

    <!-- Export section -->
    <div class="card mb-4">
      <div class="card-header">
        <span class="card-title">⬇️ Download Cloud Export</span>
      </div>
      <div class="card-body">
        <p class="text-sm mb-3">
          Downloads all cloud-synced records as a JSON file compatible with the
          Hisab Kitab app's import workflow. A SHA-256 checksum is included and
          can be verified below.
        </p>
        <button class="btn btn-primary" id="btn-download-export">
          ⬇️ Download Firestore Export
        </button>
        <div id="export-status" class="banner" style="margin-top:1rem;display:none;"></div>
      </div>
    </div>

    <!-- Integrity check section -->
    <div class="card mb-4">
      <div class="card-header">
        <span class="card-title">🔍 Backup Integrity Check</span>
      </div>
      <div class="card-body">
        <p class="text-sm mb-3">
          Upload any Hisab Kitab backup JSON file (from the app or from
          a previous panel export) to verify its SHA-256 checksum.
          The checksum is recomputed in your browser and compared to the
          value embedded in the file.
        </p>
        <label for="backup-file-input" class="btn btn-secondary" style="cursor:pointer;">
          📁 Choose backup file…
        </label>
        <input type="file" id="backup-file-input" accept=".json,application/json"
               style="position:absolute;left:-9999px;" aria-label="Choose backup file">
        <span id="selected-filename" class="text-muted text-sm ml-2"></span>
        <button class="btn btn-primary" id="btn-verify" disabled style="margin-left:0.5rem;">
          🔍 Verify Checksum
        </button>
        <div id="verify-result" class="banner" style="margin-top:1rem;display:none;"></div>
      </div>
    </div>

    <!-- Recovery note -->
    <div class="banner readonly">
      <span class="banner-icon">🛟</span>
      <div>
        To restore from a backup, transfer the JSON file to the phone and use
        <strong>Hisab Kitab → Settings → Import / Restore from Backup</strong>.
        See the <button class="btn btn-sm btn-secondary" id="link-to-recovery"
          style="display:inline;padding:0.1rem 0.4rem;">Recovery Guide →</button>
        for step-by-step instructions.
      </div>
    </div>
  `;

  // Wire up download
  let selectedFile = null;

  document.getElementById('btn-download-export').addEventListener('click', () => {
    downloadExport(householdId, document.getElementById('export-status'));
  });

  // Wire up file picker
  const fileInput    = document.getElementById('backup-file-input');
  const fileLabel    = document.getElementById('selected-filename');
  const btnVerify    = document.getElementById('btn-verify');

  fileInput.addEventListener('change', () => {
    selectedFile = fileInput.files[0] || null;
    fileLabel.textContent = selectedFile ? selectedFile.name : '';
    btnVerify.disabled = !selectedFile;
    document.getElementById('verify-result').style.display = 'none';
  });

  document.querySelector('label[for="backup-file-input"]').addEventListener('click', () => {
    fileInput.click();
  });

  btnVerify.addEventListener('click', () => {
    if (selectedFile) {
      verifyBackupFile(selectedFile, document.getElementById('verify-result'));
    }
  });

  document.getElementById('link-to-recovery')?.addEventListener('click', () => {
    navigate('recovery');
  });
}

function esc(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g,'&amp;').replace(/</g,'&lt;')
    .replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}
