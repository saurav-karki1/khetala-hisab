/**
 * js/views/recovery-view.js
 * ─────────────────────────
 * Recovery workflow documentation view.
 * Static — read-only. No executable operations performed here.
 * Documents the recovery steps for the household owner.
 */

export function renderRecovery(container, householdId, navigate) {
  container.innerHTML = `
    <h2 class="section-title">🛟 Recovery Guide</h2>

    <div class="banner readonly mb-4">
      <span class="banner-icon">🔒</span>
      <div>
        <strong>Documentation only.</strong>
        This page describes the recovery workflow. No data is modified
        by reading this page. All recovery operations are performed using
        the Hisab Kitab mobile app.
      </div>
    </div>

    <!-- Recovery scenarios -->
    <div class="card mb-4">
      <div class="card-header">
        <span class="card-title">📋 When to Use Each Recovery Path</span>
      </div>
      <div class="card-body">
        <table>
          <thead>
            <tr>
              <th>Scenario</th>
              <th>Best Recovery Path</th>
              <th>Data Risk</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <td>New phone; all records were synced to Firestore</td>
              <td>Sign in to Hisab Kitab with the same Google account → app auto-recovers from cloud</td>
              <td style="color:var(--color-success);">Low — cloud has all synced records</td>
            </tr>
            <tr>
              <td>Phone lost; some records were not yet synced</td>
              <td>Cloud auto-recovery restores synced records. Unsynced records since last sync are lost.</td>
              <td style="color:var(--color-warning);">Medium — unsynced records since last sync cannot be recovered from cloud</td>
            </tr>
            <tr>
              <td>Have an in-app JSON backup file</td>
              <td>App → Settings → Import / Restore from Backup → select JSON file</td>
              <td style="color:var(--color-success);">Lowest — backup includes all local records at export time</td>
            </tr>
            <tr>
              <td>Have a panel cloud export JSON file</td>
              <td>App → Settings → Import / Restore from Backup → select JSON file (cloud-synced records only)</td>
              <td style="color:var(--color-warning);">Medium — cloud export only has synced records</td>
            </tr>
            <tr>
              <td>Accidental entries entered on Firestore</td>
              <td>Void the unwanted records using the Hisab Kitab app → audit trail. Import does not delete cloud records.</td>
              <td style="color:var(--color-warning);">Import merges — does not roll back Firestore to an older state</td>
            </tr>
            <tr>
              <td>Data corruption in Firestore (unlikely)</td>
              <td>Import most recent verified in-app backup → app re-syncs to Firestore</td>
              <td style="color:var(--color-success);">Low — import + sync restores Firestore from backup</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Limitation notice -->
    <div class="banner warning mb-4">
      <span class="banner-icon">⚠️</span>
      <div>
        <strong>Unsynchronized local records cannot be recovered through this panel.</strong>
        Records entered on the phone but not yet synced to Firestore exist only
        in the phone's local SQLite database. This panel has no access to the
        SQLite file. The only way to preserve these records is:
        <ol style="margin-top:0.4rem;padding-left:1.25rem;line-height:1.8;">
          <li>Perform regular in-app backups (Settings → Export / Backup Data)
              and store the file externally (Google Drive, USB, email).</li>
          <li>Sync to Firestore before the phone is lost or reset (requires internet).</li>
        </ol>
        A future workflow could allow exporting from the phone and importing into
        this panel for visibility, but this is not implemented in the current version.
      </div>
    </div>

    <!-- Step-by-step: import from backup -->
    <div class="card mb-4">
      <div class="card-header">
        <span class="card-title">📱 Restore from Backup File (Step-by-Step)</span>
      </div>
      <div class="card-body">
        <ol style="line-height:2.2;padding-left:1.25rem;">
          <li>
            <strong>Verify the backup file first.</strong>
            Go to <button class="btn btn-sm btn-secondary" id="link-to-backup"
              style="display:inline;padding:0.1rem 0.4rem;">Backup &amp; Export</button>
            → upload the file → confirm <span style="color:var(--color-success);font-weight:600;">VERIFIED</span>.
            Do not restore a file that shows <span style="color:var(--color-danger);font-weight:600;">CHECKSUM MISMATCH</span>.
          </li>
          <li>
            <strong>Transfer the JSON file to the phone.</strong>
            Use Google Drive, USB, or email to place the backup file in a
            location the phone can access (Files app or Downloads folder).
          </li>
          <li>
            <strong>Open the Hisab Kitab app.</strong>
            Navigate to <em>Settings</em> (bottom nav bar, rightmost tab).
          </li>
          <li>
            <strong>Tap "Import / Restore from Backup."</strong>
            Select the backup JSON file from the file picker.
          </li>
          <li>
            <strong>Review the import preview.</strong>
            The app shows: <em>N new records to import, M duplicates skipped.</em>
            Verify the counts look reasonable. Duplicates are safe — they are
            skipped, not re-inserted.
          </li>
          <li>
            <strong>Type <code>IMPORT</code> to confirm.</strong>
            This is a two-step confirmation. The import is additive —
            it will not delete or overwrite existing records.
          </li>
          <li>
            <strong>Verify balances after import.</strong>
            Check several worker accounts. Compare against your handwritten
            notebook or last known balances. If anything looks wrong, use
            the audit log (app or panel) to trace the import events.
          </li>
          <li>
            <strong>Sync to Firestore.</strong>
            The app will initiate sync automatically after import. Verify
            the sync status indicator shows "All synced."
          </li>
        </ol>

        <div class="banner danger mt-4" style="margin-bottom:0;">
          <span class="banner-icon">⚠️</span>
          <div>
            <strong>Import does not roll back Firestore.</strong>
            If Firestore contains records that are absent from the backup
            (e.g., entered after the backup was made on another device),
            those records are preserved and merged — this is correct behaviour.
            To remove unwanted Firestore records, void them manually using
            the Hisab Kitab app's void workflow, then export a fresh backup.
          </div>
        </div>
      </div>
    </div>

    <!-- Step-by-step: cloud auto-recovery (new phone) -->
    <div class="card mb-4">
      <div class="card-header">
        <span class="card-title">☁️ Cloud Auto-Recovery (New Phone)</span>
      </div>
      <div class="card-body">
        <ol style="line-height:2.2;padding-left:1.25rem;">
          <li>Install the Hisab Kitab app on the new phone.</li>
          <li>Open the app. Tap <em>Sign In</em> and sign in with the same Google account.</li>
          <li>
            The app will detect the existing cloud household and present a
            <em>"Connect &amp; Download Data"</em> banner.
          </li>
          <li>
            Tap the banner to initiate cloud household recovery.
            All synced records are downloaded sequentially from Firestore.
          </li>
          <li>
            Verify balances. Any records entered on the old phone after
            the last sync are not present and must be re-entered manually
            (or imported from a JSON backup if one was exported).
          </li>
        </ol>

        <div class="banner warning mt-4" style="margin-bottom:0;">
          <span class="banner-icon">⚠️</span>
          <div>
            Cloud recovery only restores records that reached Firestore.
            <strong>Records created offline and never synced are permanently lost</strong>
            unless you have a JSON backup file from the in-app export.
            This is a documented limitation of the free-tier, no-Cloud-Functions
            architecture. Regular in-app backups are the mitigation.
          </div>
        </div>
      </div>
    </div>

    <!-- Backup best practices -->
    <div class="card mb-4">
      <div class="card-header">
        <span class="card-title">✅ Backup Best Practices</span>
      </div>
      <div class="card-body">
        <ul style="line-height:2;padding-left:1.25rem;">
          <li>Export from the Hisab Kitab app <strong>at least once a week</strong>
              (app warns after 7 days without export).</li>
          <li>Export after every significant work session (large batch of entries).</li>
          <li>Store backup files in at least two locations:
              e.g., Google Drive <em>and</em> USB drive.</li>
          <li>Verify every backup after saving it (use the Integrity Check on this page).</li>
          <li>Label backup files with dates: <code>hisab-kitab-2026-10-23.json</code></li>
          <li>Keep the three most recent backup files. Do not keep only one.</li>
          <li>Test restoration periodically. A backup that has not been tested
              is not a reliable backup.</li>
        </ul>
      </div>
    </div>
  `;

  document.getElementById('link-to-backup')?.addEventListener('click', () => {
    navigate('backup');
  });
}
