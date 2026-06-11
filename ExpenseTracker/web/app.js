// app.js — Main application: router, views, modal, charts

// ══════════════════════════════════════════════════════════════
// CATEGORIES
// ══════════════════════════════════════════════════════════════

const CATS = [
  { id: 'Food',          label: 'Alimentação',  icon: '🍽️',  color: '#F97316' },
  { id: 'Transport',     label: 'Transporte',   icon: '🚗',  color: '#3B82F6' },
  { id: 'Housing',       label: 'Moradia',      icon: '🏠',  color: '#92400E' },
  { id: 'Health',        label: 'Saúde',        icon: '❤️',  color: '#EF4444' },
  { id: 'Entertainment', label: 'Lazer',        icon: '🎬',  color: '#8B5CF6' },
  { id: 'Education',     label: 'Educação',     icon: '📚',  color: '#10B981' },
  { id: 'Shopping',      label: 'Compras',      icon: '🛍️',  color: '#EC4899' },
  { id: 'Investment',    label: 'Investimento', icon: '📈',  color: '#14B8A6' },
  { id: 'Other',         label: 'Outros',       icon: '⚙️',  color: '#6B7280' },
];

const CAT_MAP = Object.fromEntries(CATS.map(c => [c.id, c]));
function cat(id) { return CAT_MAP[id] || { id, label: id, icon: '💸', color: '#6B7280' }; }

// ══════════════════════════════════════════════════════════════
// UTILITIES
// ══════════════════════════════════════════════════════════════

const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });
const fmt  = v => BRL.format(v);

const DATE_FMT = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric' });
const fmtDate  = iso => DATE_FMT.format(new Date(iso + 'T12:00:00'));

const MONTH_FMT = new Intl.DateTimeFormat('pt-BR', { month: 'long', year: 'numeric' });
const fmtMonth  = (y, m) => MONTH_FMT.format(new Date(y, m - 1, 1));

function monthKeyOf(iso) {
  const d = new Date(iso + 'T12:00:00');
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
}

function parseMonthKey(mk) {
  const [y, m] = mk.split('-').map(Number);
  return { year: y, month: m };
}

function el(id) { return document.getElementById(id); }
function qs(sel, root = document) { return root.querySelector(sel); }
function qsa(sel, root = document) { return [...root.querySelectorAll(sel)]; }

function h(strings, ...vals) {
  return strings.reduce((acc, s, i) => acc + s + (vals[i] !== undefined ? String(vals[i]) : ''), '');
}

function esc(s) {
  return String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}

// ══════════════════════════════════════════════════════════════
// TOAST
// ══════════════════════════════════════════════════════════════

let _toastTimer = null;
function toast(msg, duration = 2000) {
  const t = el('toast');
  t.textContent = msg;
  t.classList.remove('hidden');
  clearTimeout(_toastTimer);
  _toastTimer = setTimeout(() => t.classList.add('hidden'), duration);
}

// ══════════════════════════════════════════════════════════════
// SYNC STATUS UI
// ══════════════════════════════════════════════════════════════

const SYNC_LABELS = { idle: '', syncing: 'Sincronizando', synced: 'Sincronizado', error: 'Erro', offline: 'Offline' };

function renderSyncBadge(status, msg) {
  const label = SYNC_LABELS[status] || '';
  el('sync-badge').innerHTML = `<div class="sync-dot"></div>${label ? `<span>${esc(label)}</span>` : ''}`;
  el('sync-badge').className = `sync-badge sync-${status}`;
  el('sync-badge').title = msg || '';
}

document.addEventListener('sync-status', e => renderSyncBadge(e.detail.status, e.detail.message));

// ══════════════════════════════════════════════════════════════
// CHARTS
// ══════════════════════════════════════════════════════════════

function drawDonut(canvas, slices, total) {
  const dpr  = window.devicePixelRatio || 1;
  const size = 148;
  canvas.width  = size * dpr;
  canvas.height = size * dpr;
  canvas.style.width  = size + 'px';
  canvas.style.height = size + 'px';

  const ctx = canvas.getContext('2d');
  ctx.scale(dpr, dpr);
  ctx.clearRect(0, 0, size, size);

  const cx = size / 2, cy = size / 2, or = size / 2 - 5, ir = or * 0.6;
  const dark = window.matchMedia('(prefers-color-scheme: dark)').matches;
  const bg   = dark ? '#2C2C2E' : '#FFFFFF';
  const emptyColor = dark ? '#3A3A3C' : '#E5E7EB';

  if (!slices.length || total === 0) {
    ctx.beginPath();
    ctx.arc(cx, cy, (or + ir) / 2, 0, 2 * Math.PI);
    ctx.strokeStyle = emptyColor;
    ctx.lineWidth   = or - ir;
    ctx.stroke();
  } else {
    let angle = -Math.PI / 2;
    for (const s of slices) {
      const sweep = (s.value / total) * 2 * Math.PI;
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.arc(cx, cy, or, angle, angle + sweep - 0.015);
      ctx.closePath();
      ctx.fillStyle = s.color;
      ctx.fill();
      angle += sweep;
    }
    // punch hole
    ctx.beginPath();
    ctx.arc(cx, cy, ir, 0, 2 * Math.PI);
    ctx.fillStyle = bg;
    ctx.fill();
  }
}

function drawBar(canvas, slices) {
  const dpr  = window.devicePixelRatio || 1;
  const w    = canvas.parentElement ? canvas.parentElement.clientWidth - 32 : 300;
  const h_px = 160;
  canvas.width  = w * dpr;
  canvas.height = h_px * dpr;
  canvas.style.width  = w + 'px';
  canvas.style.height = h_px + 'px';

  const ctx = canvas.getContext('2d');
  ctx.scale(dpr, dpr);
  ctx.clearRect(0, 0, w, h_px);

  if (!slices.length) return;
  const max = Math.max(...slices.map(s => s.value));
  if (max === 0) return;

  const dark = window.matchMedia('(prefers-color-scheme: dark)').matches;
  const txtColor = dark ? '#8E8E93' : '#6B7280';

  const barW    = Math.min(28, (w / slices.length) * 0.55);
  const spacing = w / slices.length;
  const bottomY = h_px - 28;
  const chartH  = bottomY - 8;

  slices.forEach((s, i) => {
    const barH = (s.value / max) * chartH;
    const x    = i * spacing + spacing / 2 - barW / 2;
    const y    = bottomY - barH;

    const r = Math.min(6, barW / 2);
    ctx.beginPath();
    ctx.moveTo(x + r, y);
    ctx.lineTo(x + barW - r, y);
    ctx.quadraticCurveTo(x + barW, y, x + barW, y + r);
    ctx.lineTo(x + barW, bottomY);
    ctx.lineTo(x, bottomY);
    ctx.lineTo(x, y + r);
    ctx.quadraticCurveTo(x, y, x + r, y);
    ctx.closePath();
    ctx.fillStyle = s.color;
    ctx.fill();

    // Label
    ctx.fillStyle  = txtColor;
    ctx.font       = `500 10px -apple-system, sans-serif`;
    ctx.textAlign  = 'center';
    ctx.textBaseline = 'top';
    ctx.fillText(s.label.slice(0, 4), i * spacing + spacing / 2, bottomY + 4);
  });
}

// ══════════════════════════════════════════════════════════════
// ROUTER
// ══════════════════════════════════════════════════════════════

const VIEWS = { home: renderHome, history: renderHistory, budget: renderBudget, settings: renderSettings };
const TITLES = { home: 'Início', history: 'Histórico', budget: 'Orçamento', settings: 'Configurações' };
let _view = 'home';

function navigate(view) {
  if (!VIEWS[view]) return;
  _view = view;
  el('page-title').textContent = TITLES[view];

  qsa('.nav-btn[data-view]').forEach(b => b.classList.toggle('active', b.dataset.view === view));

  VIEWS[view]();
}

// ══════════════════════════════════════════════════════════════
// HOME VIEW
// ══════════════════════════════════════════════════════════════

let _chartType = 'donut';

function renderHome() {
  const now = new Date();
  const y = now.getFullYear(), m = now.getMonth() + 1;
  const expenses = DB.getExpensesForMonth(y, m);
  const mk       = DB.currentMonthKey();

  const total = expenses.reduce((s, e) => s + e.amount, 0);

  // Category totals
  const catTotals = {};
  expenses.forEach(e => { catTotals[e.category] = (catTotals[e.category] || 0) + e.amount; });
  const sorted = Object.entries(catTotals).sort((a, b) => b[1] - a[1]);
  const topCat = sorted[0] ? cat(sorted[0][0]) : null;
  const slices  = sorted.map(([id, v]) => ({ label: cat(id).label, value: v, color: cat(id).color }));

  // Budget
  const budgetRec = DB.getBudget('__overall__', mk);
  const limit     = budgetRec?.monthlyLimit || 0;
  const remaining = limit - total;
  const progPct   = limit > 0 ? Math.min(total / limit, 1) : 0;
  const progClass = progPct >= 1 ? 'danger' : progPct >= 0.8 ? 'warn' : 'primary';

  // Recent
  const recent = DB.getExpenses().slice(0, 10);

  el('main-content').innerHTML = `
    <!-- Summary card -->
    <div class="card">
      <div class="summary-header">
        <div>
          <div class="summary-month">${fmtMonth(y, m)}</div>
          <div class="summary-amount">${fmt(total)}</div>
        </div>
        ${topCat ? `<div class="summary-top-cat">
          <div class="summary-top-label">Top categoria</div>
          <div class="summary-top-value">${topCat.icon} ${esc(topCat.label)}</div>
        </div>` : ''}
      </div>

      ${limit > 0 ? `
      <div class="summary-grid">
        <div class="stat-box">
          <div class="stat-val">${fmt(limit)}</div>
          <div class="stat-lbl">Orçamento</div>
        </div>
        <div class="stat-box">
          <div class="stat-val ${remaining < 0 ? 'color-red' : 'color-green'}">${fmt(Math.abs(remaining))}</div>
          <div class="stat-lbl">${remaining < 0 ? 'Acima do limite' : 'Restante'}</div>
        </div>
      </div>
      <div class="prog-wrap">
        <div class="prog-header">
          <span>Orçamento mensal</span>
          <span>${Math.round(progPct * 100)}%</span>
        </div>
        <div class="prog-track"><div class="prog-fill ${progClass}" style="width:${progPct*100}%"></div></div>
      </div>` : `
      <div class="stat-box mt-8">
        <div class="stat-val color-green">+</div>
        <div class="stat-lbl">Configure um orçamento na aba Orçamento</div>
      </div>`}
    </div>

    <!-- Chart card -->
    ${slices.length ? `
    <div class="card">
      <div class="chart-tabs">
        <button class="chart-tab ${_chartType==='donut'?'active':''}" onclick="setChartType('donut')">🍩 Pizza</button>
        <button class="chart-tab ${_chartType==='bar'?'active':''}" onclick="setChartType('bar')">📊 Barras</button>
      </div>
      <div id="chart-area"></div>
    </div>` : ''}

    <!-- Recent transactions -->
    <div class="card">
      <div class="section-row">
        <div class="section-title">Transações Recentes</div>
        <button class="section-link" onclick="navigate('history')">Ver todas →</button>
      </div>
      ${recent.length ? renderTxList(recent, false) : `<div class="empty"><div class="empty-icon">🧾</div><div class="empty-text">Nenhuma transação ainda</div></div>`}
    </div>
  `;

  if (slices.length) renderChart(slices, total);
}

function setChartType(t) {
  _chartType = t;
  const now = new Date();
  const y = now.getFullYear(), m = now.getMonth() + 1;
  const expenses = DB.getExpensesForMonth(y, m);
  const catTotals = {};
  expenses.forEach(e => { catTotals[e.category] = (catTotals[e.category] || 0) + e.amount; });
  const sorted = Object.entries(catTotals).sort((a, b) => b[1] - a[1]);
  const total  = expenses.reduce((s, e) => s + e.amount, 0);
  const slices = sorted.map(([id, v]) => ({ label: cat(id).label, value: v, color: cat(id).color }));

  qsa('.chart-tab').forEach(b => b.classList.toggle('active', b.textContent.includes(t === 'donut' ? 'Pizza' : 'Barras')));
  renderChart(slices, total);
}

function renderChart(slices, total) {
  const area = el('chart-area');
  if (!area) return;

  if (_chartType === 'donut') {
    area.innerHTML = `<div class="chart-wrap"><canvas id="chart-canvas"></canvas><div class="legend" id="chart-legend"></div></div>`;
    const canvas = el('chart-canvas');
    drawDonut(canvas, slices, total);
    el('chart-legend').innerHTML = slices.slice(0, 6).map(s =>
      `<div class="legend-item">
        <div class="legend-dot" style="background:${s.color}"></div>
        <span class="legend-name">${esc(s.label)}</span>
        <span class="legend-val">${fmt(s.value)}</span>
      </div>`
    ).join('');
  } else {
    area.innerHTML = `<canvas id="chart-canvas"></canvas>`;
    drawBar(el('chart-canvas'), slices);
  }
}

// ══════════════════════════════════════════════════════════════
// HISTORY VIEW
// ══════════════════════════════════════════════════════════════

let _histSearch = '';
let _histCat    = '';
let _histMonth  = '';

function renderHistory() {
  el('main-content').innerHTML = `
    <div class="search-wrap">
      <span class="search-icon">🔍</span>
      <input type="search" id="hist-search" class="search-input" placeholder="Buscar despesas..." value="${esc(_histSearch)}">
    </div>
    <div class="filter-bar" id="hist-filters"></div>
    <div id="hist-list"></div>
  `;

  el('hist-search').addEventListener('input', e => { _histSearch = e.target.value; renderHistList(); });
  renderHistFilters();
  renderHistList();
}

function renderHistFilters() {
  const fb = el('hist-filters');
  if (!fb) return;

  // Month chips
  const allExpenses = DB.getExpenses();
  const months = [...new Set(allExpenses.map(e => monthKeyOf(e.date)))].sort().reverse();

  fb.innerHTML = [
    `<button class="fchip ${!_histCat && !_histMonth ? 'active' : ''}" onclick="clearHistFilters()">Todos</button>`,
    ...months.map(mk => {
      const { year: y, month: m } = parseMonthKey(mk);
      return `<button class="fchip ${_histMonth===mk?'active':''}" onclick="setHistMonth('${mk}')">${fmtMonth(y, m)}</button>`;
    }),
    ...CATS.map(c =>
      `<button class="fchip ${_histCat===c.id?'active':''}" onclick="setHistCat('${c.id}')">${c.icon} ${c.label}</button>`
    ),
  ].join('');
}

function setHistMonth(mk) { _histMonth = (_histMonth === mk ? '' : mk); _histCat = ''; renderHistFilters(); renderHistList(); }
function setHistCat(id)   { _histCat = (_histCat === id ? '' : id); _histMonth = ''; renderHistFilters(); renderHistList(); }
function clearHistFilters() { _histCat = ''; _histMonth = ''; renderHistFilters(); renderHistList(); }

function renderHistList() {
  const list = el('hist-list');
  if (!list) return;

  let expenses = DB.getExpenses();

  if (_histSearch) {
    const q = _histSearch.toLowerCase();
    expenses = expenses.filter(e =>
      e.description.toLowerCase().includes(q) ||
      e.category.toLowerCase().includes(q) ||
      cat(e.category).label.toLowerCase().includes(q)
    );
  }
  if (_histCat)   expenses = expenses.filter(e => e.category === _histCat);
  if (_histMonth) expenses = expenses.filter(e => monthKeyOf(e.date) === _histMonth);

  if (!expenses.length) {
    list.innerHTML = `<div class="empty"><div class="empty-icon">🔎</div><div class="empty-text">Nenhuma transação encontrada</div></div>`;
    return;
  }

  // Group by month
  const groups = {};
  expenses.forEach(e => {
    const mk = monthKeyOf(e.date);
    (groups[mk] || (groups[mk] = [])).push(e);
  });

  list.innerHTML = Object.keys(groups).sort().reverse().map(mk => {
    const { year: y, month: m } = parseMonthKey(mk);
    const grpTotal = groups[mk].reduce((s, e) => s + e.amount, 0);
    return `
      <div class="month-group">
        <div class="month-header">
          <span>${fmtMonth(y, m)}</span>
          <span>${fmt(grpTotal)}</span>
        </div>
        <div class="card" style="padding:0 16px;">${renderTxList(groups[mk], true)}</div>
      </div>`;
  }).join('');
}

// ══════════════════════════════════════════════════════════════
// SHARED TRANSACTION LIST
// ══════════════════════════════════════════════════════════════

function renderTxList(expenses, showDelete) {
  return expenses.map(e => {
    const c = cat(e.category);
    return `<div class="tx-item" id="tx-${e.id}">
      <div class="tx-icon" style="background:${c.color}22">${c.icon}</div>
      <div class="tx-info">
        <div class="tx-cat">${esc(c.label)}</div>
        ${e.description ? `<div class="tx-desc">${esc(e.description)}</div>` : ''}
        <div class="tx-date">${fmtDate(e.date)}</div>
      </div>
      <div class="tx-right">
        <div class="tx-amount">${fmt(e.amount)}</div>
        ${!e.isSynced ? '<div class="tx-unsynced">⏳</div>' : ''}
      </div>
      ${showDelete ? `<button class="tx-del-btn" onclick="deleteExpense('${e.id}')">🗑</button>` : ''}
    </div>`;
  }).join('');
}

function deleteExpense(id) {
  if (!confirm('Excluir esta despesa?')) return;
  DB.deleteExpense(id);
  const item = document.getElementById(`tx-${id}`);
  if (item) item.remove();
  if (_view === 'home') renderHome();
  toast('Despesa excluída');
}

// ══════════════════════════════════════════════════════════════
// BUDGET VIEW
// ══════════════════════════════════════════════════════════════

function renderBudget() {
  const now = new Date();
  const y = now.getFullYear(), m = now.getMonth() + 1;
  const mk = DB.currentMonthKey();
  const expenses = DB.getExpensesForMonth(y, m);

  const spent = {};
  expenses.forEach(e => { spent[e.category] = (spent[e.category] || 0) + e.amount; });
  const totalSpent = Object.values(spent).reduce((a, b) => a + b, 0);

  const overallBudget = DB.getBudget('__overall__', mk);

  const rows = [
    { key: '__overall__', label: 'Total Geral', icon: '📊', spent: totalSpent, budget: overallBudget },
    ...CATS.map(c => ({ key: c.id, label: c.label, icon: c.icon, spent: spent[c.id] || 0, budget: DB.getBudget(c.id, mk) })),
  ];

  el('main-content').innerHTML = `
    <div class="card-title" style="padding:0 4px 8px">${fmtMonth(y, m)}</div>
    <div class="card" style="padding:0 16px">
      ${rows.map(r => renderBudgetRow(r, mk)).join('')}
    </div>
    <p style="font-size:12px;color:var(--txt3);text-align:center;padding:12px 0">
      Toque em "Editar" para definir um limite mensal.
    </p>
  `;
}

function renderBudgetRow(r, mk) {
  const limit   = r.budget?.monthlyLimit || 0;
  const pct     = limit > 0 ? Math.min(r.spent / limit, 1) : 0;
  const over    = limit > 0 && r.spent > limit;
  const cls     = over ? 'danger' : pct >= 0.8 ? 'warn' : r.key === '__overall__' ? 'primary' : 'good';
  const editId  = `edit-${r.key.replace(/\W/g, '_')}`;

  return `<div class="budget-row" id="brow-${r.key.replace(/\W/g,'_')}">
    <div class="budget-row-hdr">
      <div class="budget-label">${r.icon} ${esc(r.label)}</div>
      <div class="budget-amounts">
        <strong class="${over ? 'color-red' : ''}">${fmt(r.spent)}</strong>
        ${limit > 0 ? `/ ${fmt(limit)}` : '<span style="font-size:11px;color:var(--txt3)">Sem limite</span>'}
      </div>
    </div>
    ${limit > 0 ? `<div class="prog-track mb-4"><div class="prog-fill ${cls}" style="width:${pct*100}%"></div></div>` : ''}
    <div class="budget-edit" id="${editId}" style="display:none">
      <input type="number" class="budget-inp" placeholder="Limite (R$)" min="0" step="10"
             value="${limit > 0 ? limit : ''}" data-key="${esc(r.key)}" data-mk="${esc(mk)}">
      <button class="budget-save" onclick="saveBudget('${r.key.replace(/\W/g,'_')}','${esc(r.key)}','${esc(mk)}')">✓</button>
      ${limit > 0 ? `<button class="budget-clear" onclick="clearBudget('${r.key.replace(/\W/g,'_')}','${esc(r.key)}','${esc(mk)}')">✕</button>` : ''}
    </div>
    <button class="btn-sm btn-ghost" style="margin-top:6px;font-size:12px" onclick="toggleBudgetEdit('${editId}')">Editar</button>
  </div>`;
}

function toggleBudgetEdit(editId) {
  const div = el(editId);
  if (!div) return;
  const hidden = div.style.display === 'none';
  div.style.display = hidden ? 'flex' : 'none';
  if (hidden) div.querySelector('input')?.focus();
}

function saveBudget(rowId, key, mk) {
  const inp = document.querySelector(`#edit-${rowId} input`);
  if (!inp) return;
  const val = parseFloat(inp.value);
  if (isNaN(val) || val < 0) { toast('Valor inválido'); return; }
  DB.setBudget(key, val, mk);
  toast('Orçamento salvo ✓');
  renderBudget();
}

function clearBudget(rowId, key, mk) {
  DB.deleteBudget(key, mk);
  toast('Limite removido');
  renderBudget();
}

// ══════════════════════════════════════════════════════════════
// SETTINGS VIEW
// ══════════════════════════════════════════════════════════════

function renderSettings() {
  const signedIn   = Sync.isSignedIn();
  const folderName = Sync.getFolderName();
  const fileId     = Sync.getFileId();
  const { status, message } = Sync.getStatus();
  const online = navigator.onLine;

  el('main-content').innerHTML = `
    <div class="settings-group">
      <div class="settings-label">OneDrive</div>
      ${signedIn ? `
        <div class="settings-item"><span>Conta</span><span class="settings-value">${esc(Sync.userName())}</span></div>
        ${folderName ? `<div class="settings-item"><span>Pasta</span><span class="settings-value">📁 ${esc(folderName)}</span></div>` : ''}
        ${fileId ? `<div class="settings-item"><span>Arquivo</span><span class="settings-value">📄 expenses.xlsx</span></div>` : ''}
        <div class="settings-item">
          <span>Sincronização</span>
          <div class="sync-badge sync-${status}"><div class="sync-dot"></div><span>${SYNC_LABELS[status]||''}</span></div>
        </div>
        <div class="settings-item">
          <span>Sincronizar agora</span>
          <button class="btn-sm" onclick="manualSync()" ${!online?'disabled':''}>↻ Sync</button>
        </div>
        ${!fileId ? `
        <div class="settings-item">
          <span>Selecionar pasta</span>
          <button class="btn-sm" onclick="openFolderPicker()">Escolher</button>
        </div>` : ''}
        <div class="settings-item">
          <span>Desconectar</span>
          <button class="btn-sm btn-red" onclick="signOutOneDrive()">Sair</button>
        </div>
      ` : `
        <div class="settings-item">
          <span>Conectar OneDrive</span>
          <button class="btn-sm" onclick="signInOneDrive()">Entrar</button>
        </div>
        <p style="font-size:12px;color:var(--txt3);padding:4px">
          Configure o CLIENT_ID em sync.js e registre o app no Azure AD para ativar o sync.
        </p>
      `}
    </div>

    <div class="settings-group">
      <div class="settings-label">Rede</div>
      <div class="settings-item">
        <span>Conexão</span>
        <span class="settings-value">${online ? '🟢 Online' : '🔴 Offline'}</span>
      </div>
    </div>

    <div class="settings-group">
      <div class="settings-label">Dados</div>
      <div class="settings-item">
        <span>Despesas locais</span>
        <span class="settings-value">${DB.getExpenses().length} registros</span>
      </div>
      <div class="settings-item">
        <span>Pendentes de sync</span>
        <span class="settings-value">${DB.getSyncQueue().length}</span>
      </div>
      <div class="settings-item">
        <span>Limpar todos os dados</span>
        <button class="btn-sm btn-red" onclick="clearAllData()">Limpar</button>
      </div>
    </div>

    <div class="settings-group">
      <div class="settings-label">Sobre</div>
      <div class="settings-item"><span>Versão</span><span class="settings-value">1.0.0</span></div>
      <div class="settings-item"><span>Armazenamento</span><span class="settings-value">localStorage</span></div>
    </div>
  `;
}

async function signInOneDrive() {
  try {
    await Sync.signIn();
    toast('Conectado ao OneDrive ✓');
    renderSettings();
    openFolderPicker();
  } catch (e) {
    toast(`Erro: ${e.message}`);
  }
}

async function signOutOneDrive() {
  if (!confirm('Desconectar do OneDrive?\nDados locais serão preservados.')) return;
  await Sync.signOut();
  toast('Desconectado');
  renderSettings();
}

async function manualSync() {
  toast('Sincronizando…');
  await Sync.syncPending();
  const { status } = Sync.getStatus();
  toast(status === 'synced' ? 'Sincronizado ✓' : 'Erro na sincronização');
  renderSettings();
}

async function openFolderPicker() {
  el('main-content').innerHTML = `<div class="empty"><div class="empty-icon">☁️</div><div class="empty-text">Carregando pastas…</div></div>`;
  try {
    const folders = await Sync.listFolders();
    el('main-content').innerHTML = `
      <div class="card-title" style="padding:0 4px 10px">Escolha uma pasta no OneDrive</div>
      <div class="card" style="margin-bottom:12px">
        <div class="form-group" style="margin-bottom:0">
          <label class="form-label">Criar nova pasta</label>
          <div style="display:flex;gap:8px">
            <input type="text" id="new-folder-name" class="text-inp" placeholder="Ex: ExpenseTracker" value="ExpenseTracker">
            <button class="btn-sm" onclick="createAndSelectFolder()" style="white-space:nowrap">+ Criar</button>
          </div>
        </div>
      </div>
      ${folders.length ? `
      <div class="card-title" style="padding:0 4px 8px">Pastas existentes</div>
      <div class="card" style="padding:0 16px">
        ${folders.map(f => `
          <div class="tx-item" style="cursor:pointer" onclick="selectFolder('${esc(f.id)}','${esc(f.name)}')">
            <div class="tx-icon" style="background:#3B82F622">📁</div>
            <div class="tx-info"><div class="tx-cat">${esc(f.name)}</div></div>
            <span style="color:var(--txt3)">→</span>
          </div>`).join('')}
      </div>` : ''}
      <button class="btn btn-outline" style="margin-top:12px" onclick="renderSettings()">Cancelar</button>
    `;
  } catch (e) {
    toast(`Erro: ${e.message}`);
    renderSettings();
  }
}

async function createAndSelectFolder() {
  const name = el('new-folder-name')?.value?.trim();
  if (!name) return;
  await _setupFolder(name);
}

async function selectFolder(id, name) {
  await _setupFolder(name, id);
}

async function _setupFolder(name, existingId) {
  el('main-content').innerHTML = `<div class="empty"><div class="empty-icon">⏳</div><div class="empty-text">Configurando…</div></div>`;
  try {
    await Sync.setupFolder(name);
    toast('OneDrive configurado ✓');
    await Sync.syncPending();
    navigate('settings');
  } catch (e) {
    toast(`Erro: ${e.message}`);
    renderSettings();
  }
}

function clearAllData() {
  if (!confirm('Apagar TODOS os dados locais?\nEsta ação não pode ser desfeita.')) return;
  ['et_expenses','et_budgets','et_sync_queue'].forEach(k => localStorage.removeItem(k));
  toast('Dados apagados');
  renderHome();
  navigate('home');
}

// ══════════════════════════════════════════════════════════════
// ADD EXPENSE MODAL
// ══════════════════════════════════════════════════════════════

let _selCat  = 'Food';
let _selDate = DB.today();

function openModal() {
  _selCat  = 'Food';
  _selDate = DB.today();
  el('expense-amount').value  = '';
  el('expense-desc').value    = '';
  el('expense-date').value    = _selDate;
  el('expense-error').classList.add('hidden');
  renderCategoryPicker();
  el('add-modal').classList.remove('hidden');
  setTimeout(() => el('expense-amount').focus(), 100);
}

function closeModal() {
  el('add-modal').classList.add('hidden');
}

function renderCategoryPicker() {
  el('category-picker').innerHTML = CATS.map(c =>
    `<button class="cat-chip ${c.id === _selCat ? 'selected' : ''}" onclick="selectCat('${c.id}')">
      <span class="cat-icon">${c.icon}</span>
      <span class="cat-label">${c.label}</span>
    </button>`
  ).join('');
}

function selectCat(id) {
  _selCat = id;
  qsa('.cat-chip').forEach(b => {
    const match = CATS.find(c => c.label === b.querySelector('.cat-label')?.textContent);
    b.classList.toggle('selected', match?.id === id);
  });
}

function saveExpense() {
  const amtRaw = el('expense-amount').value;
  const amount = parseFloat(amtRaw.replace(',', '.'));
  if (!amtRaw || isNaN(amount) || amount <= 0) {
    el('expense-error').textContent = 'Insira um valor válido.';
    el('expense-error').classList.remove('hidden');
    return;
  }

  const date = el('expense-date').value || DB.today();
  const desc = el('expense-desc').value.trim();

  DB.addExpense({ amount, category: _selCat, description: desc, date });
  closeModal();
  toast('Despesa salva ✓');
  if (_view === 'home') renderHome();
  else if (_view === 'history') renderHistList();

  Sync.syncPending();
}

// ══════════════════════════════════════════════════════════════
// INIT
// ══════════════════════════════════════════════════════════════

function init() {
  DB.seedIfNeeded();

  // Nav buttons
  qsa('.nav-btn[data-view]').forEach(b => {
    b.addEventListener('click', () => navigate(b.dataset.view));
  });

  // FAB
  el('fab-btn').addEventListener('click', openModal);

  // Modal
  el('modal-backdrop').addEventListener('click', closeModal);
  el('modal-close-btn').addEventListener('click', closeModal);
  el('save-expense-btn').addEventListener('click', saveExpense);

  // Submit on Enter in amount
  el('expense-amount').addEventListener('keydown', e => { if (e.key === 'Enter') saveExpense(); });

  // Sync status update
  const { status, message } = Sync.getStatus();
  renderSyncBadge(navigator.onLine ? status : 'offline', message);

  // Initial view
  navigate('home');
}

document.addEventListener('DOMContentLoaded', init);
