// sync.js — MSAL (web) + Microsoft Graph API sync
// MSAL loaded from CDN in index.html (msal-browser)
// Replace CLIENT_ID with your Azure AD App Registration value.

const Sync = (() => {
  const CLIENT_ID  = 'YOUR_CLIENT_ID_HERE';
  const TENANT_ID  = 'common';
  const SCOPES     = ['Files.ReadWrite', 'offline_access'];
  const GRAPH      = 'https://graph.microsoft.com/v1.0';

  let msalApp = null;
  let account = null;
  let _status = 'idle';   // idle | syncing | synced | error | offline
  let _message = '';

  // ── Init ─────────────────────────────────────────────────

  async function init() {
    if (CLIENT_ID === 'YOUR_CLIENT_ID_HERE') return;
    if (typeof msal === 'undefined') return;

    msalApp = new msal.PublicClientApplication({
      auth: {
        clientId:    CLIENT_ID,
        authority:   `https://login.microsoftonline.com/${TENANT_ID}`,
        redirectUri: window.location.href.split('#')[0],
      },
      cache: { cacheLocation: 'localStorage' },
    });

    await msalApp.initialize();
    const accounts = msalApp.getAllAccounts();
    if (accounts.length > 0) account = accounts[0];

    window.addEventListener('online',  () => syncPending());
    window.addEventListener('offline', () => _setStatus('offline'));

    if (account) syncPending();
  }

  // ── Auth ─────────────────────────────────────────────────

  async function signIn() {
    if (!msalApp) throw new Error('MSAL not initialized. Set CLIENT_ID in sync.js.');
    const result = await msalApp.loginPopup({ scopes: SCOPES });
    account = result.account;
    return result;
  }

  async function signOut() {
    if (!msalApp || !account) return;
    await msalApp.logoutPopup({ account });
    account = null;
    ['et_onedrive_file_id','et_onedrive_folder_id','et_onedrive_folder_name']
      .forEach(k => localStorage.removeItem(k));
    _setStatus('idle');
  }

  async function _token() {
    if (!msalApp || !account) throw new Error('Not signed in');
    try {
      const r = await msalApp.acquireTokenSilent({ scopes: SCOPES, account });
      return r.accessToken;
    } catch {
      const r = await msalApp.acquireTokenPopup({ scopes: SCOPES });
      account = r.account;
      return r.accessToken;
    }
  }

  function isSignedIn() { return account !== null; }
  function userName()   { return account?.username || account?.name || ''; }

  // ── Graph helpers ─────────────────────────────────────────

  async function _graph(path, opts = {}) {
    const token = await _token();
    const res = await fetch(`${GRAPH}${path}`, {
      ...opts,
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
        ...(opts.headers || {}),
      },
    });
    if (!res.ok) {
      const text = await res.text().catch(() => '');
      throw new Error(`Graph ${res.status}: ${text.slice(0, 120)}`);
    }
    if (res.status === 204) return null;
    return res.json();
  }

  // ── Folder / file setup ───────────────────────────────────

  async function listFolders() {
    const data = await _graph('/me/drive/root/children');
    return (data.value || []).filter(f => f.folder);
  }

  async function setupFolder(folderName) {
    // Find or create folder
    const root = await _graph('/me/drive/root/children');
    let folder = (root.value || []).find(f => f.name === folderName && f.folder);
    if (!folder) {
      folder = await _graph('/me/drive/root/children', {
        method: 'POST',
        body: JSON.stringify({ name: folderName, folder: {}, '@microsoft.graph.conflictBehavior': 'rename' }),
      });
    }
    localStorage.setItem('et_onedrive_folder_id',   folder.id);
    localStorage.setItem('et_onedrive_folder_name', folder.name);

    // Find or create expenses.xlsx
    const children = await _graph(`/me/drive/items/${folder.id}/children`);
    let file = (children.value || []).find(f => f.name === 'expenses.xlsx');
    if (!file) {
      const token = await _token();
      const res = await fetch(`${GRAPH}/me/drive/items/${folder.id}:/expenses.xlsx:/content`, {
        method: 'PUT',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        },
        body: new Uint8Array(0),
      });
      file = await res.json();
    }
    localStorage.setItem('et_onedrive_file_id', file.id);

    // Ensure sheet structure
    await _ensureSheets(file.id);

    return { folder, file };
  }

  async function _ensureSheets(fileId) {
    try {
      // Create Transactions sheet with table
      await _graph(`/me/drive/items/${fileId}/workbook/worksheets/add`, {
        method: 'POST',
        body: JSON.stringify({ name: 'Transactions' }),
      });
      await _graph(`/me/drive/items/${fileId}/workbook/worksheets/Transactions/tables/add`, {
        method: 'POST',
        body: JSON.stringify({ address: 'A1:F1', hasHeaders: true }),
      });
    } catch { /* Sheets may already exist */ }
  }

  // ── Sync ─────────────────────────────────────────────────

  async function syncPending() {
    if (!isSignedIn()) return;
    if (!navigator.onLine) { _setStatus('offline'); return; }

    const queue = DB.getSyncQueue();
    if (!queue.length) { _setStatus('synced'); return; }

    const fileId = localStorage.getItem('et_onedrive_file_id');
    if (!fileId) return;

    _setStatus('syncing');

    for (const item of queue) {
      const expenses = DB.getExpenses();
      const expense  = expenses.find(e => e.id === item.expenseId);
      if (!expense) { DB.removeSyncItem(item.id); continue; }
      try {
        await _graph(
          `/me/drive/items/${fileId}/workbook/worksheets/Transactions/tables/ExpensesTable/rows/add`,
          { method: 'POST', body: JSON.stringify({ values: [[
            expense.id, expense.date, expense.amount,
            expense.category, expense.description, expense.createdAt,
          ]] }) }
        );
        DB.markSynced(expense.id);
        DB.removeSyncItem(item.id);
      } catch (err) {
        _setStatus('error', err.message);
        return;
      }
    }
    _setStatus('synced');
  }

  // ── Status ────────────────────────────────────────────────

  function _setStatus(s, msg = '') {
    _status  = s;
    _message = msg;
    document.dispatchEvent(new CustomEvent('sync-status', { detail: { status: s, message: msg } }));
  }

  function getStatus() { return { status: _status, message: _message }; }
  function getFolderName() { return localStorage.getItem('et_onedrive_folder_name') || ''; }
  function getFileId()     { return localStorage.getItem('et_onedrive_file_id') || ''; }

  init();

  return { signIn, signOut, isSignedIn, userName, listFolders, setupFolder, syncPending, getStatus, getFolderName, getFileId };
})();
