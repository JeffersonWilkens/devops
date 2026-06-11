// db.js — LocalStorage persistence layer (replaces Core Data)

const DB = (() => {
  const K = {
    EXPENSES:   'et_expenses',
    BUDGETS:    'et_budgets',
    SYNC_QUEUE: 'et_sync_queue',
  };

  function uid() {
    if (crypto.randomUUID) return crypto.randomUUID();
    return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, c => {
      const r = Math.random() * 16 | 0;
      return (c === 'x' ? r : (r & 0x3 | 0x8)).toString(16);
    });
  }

  function load(key) {
    try { return JSON.parse(localStorage.getItem(key) || '[]'); }
    catch { return []; }
  }

  function save(key, data) {
    localStorage.setItem(key, JSON.stringify(data));
  }

  // ── Expenses ──────────────────────────────────────────────

  function getExpenses() {
    return load(K.EXPENSES).sort((a, b) => new Date(b.date) - new Date(a.date));
  }

  function addExpense({ amount, category, description, date }) {
    const expenses = load(K.EXPENSES);
    const e = {
      id:          uid(),
      amount:      parseFloat(amount),
      category,
      description: description || '',
      date:        date || today(),
      createdAt:   new Date().toISOString(),
      isSynced:    false,
    };
    expenses.push(e);
    save(K.EXPENSES, expenses);
    _enqueue(e.id);
    return e;
  }

  function deleteExpense(id) {
    save(K.EXPENSES, load(K.EXPENSES).filter(e => e.id !== id));
  }

  function markSynced(id) {
    const list = load(K.EXPENSES);
    const i = list.findIndex(e => e.id === id);
    if (i >= 0) { list[i].isSynced = true; save(K.EXPENSES, list); }
  }

  function getExpensesForMonth(year, month) {
    return load(K.EXPENSES).filter(e => {
      const d = new Date(e.date + 'T12:00:00');
      return d.getFullYear() === year && d.getMonth() + 1 === month;
    });
  }

  // ── Budgets ───────────────────────────────────────────────

  function getBudget(categoryKey, monthKey) {
    return load(K.BUDGETS).find(b => b.category === categoryKey && b.month === monthKey);
  }

  function setBudget(categoryKey, amount, monthKey) {
    const list = load(K.BUDGETS);
    const i = list.findIndex(b => b.category === categoryKey && b.month === monthKey);
    if (i >= 0) { list[i].monthlyLimit = parseFloat(amount); }
    else { list.push({ id: uid(), category: categoryKey, monthlyLimit: parseFloat(amount), month: monthKey }); }
    save(K.BUDGETS, list);
  }

  function getBudgetsForMonth(monthKey) {
    return load(K.BUDGETS).filter(b => b.month === monthKey);
  }

  function deleteBudget(categoryKey, monthKey) {
    save(K.BUDGETS, load(K.BUDGETS).filter(b => !(b.category === categoryKey && b.month === monthKey)));
  }

  // ── Sync queue ────────────────────────────────────────────

  function _enqueue(expenseId) {
    const q = load(K.SYNC_QUEUE);
    q.push({ id: uid(), expenseId, operation: 'append', createdAt: new Date().toISOString(), retryCount: 0 });
    save(K.SYNC_QUEUE, q);
  }

  function getSyncQueue() { return load(K.SYNC_QUEUE); }
  function removeSyncItem(id) { save(K.SYNC_QUEUE, load(K.SYNC_QUEUE).filter(i => i.id !== id)); }

  // ── Utilities ─────────────────────────────────────────────

  function today() { return new Date().toISOString().split('T')[0]; }

  function currentMonthKey() {
    const n = new Date();
    return `${n.getFullYear()}-${String(n.getMonth() + 1).padStart(2, '0')}`;
  }

  // ── Seed data ─────────────────────────────────────────────

  function seedIfNeeded() {
    if (load(K.EXPENSES).length > 0) return;

    const now = new Date();
    const ago = days => {
      const d = new Date(now);
      d.setDate(d.getDate() - days);
      return d.toISOString().split('T')[0];
    };

    const seeds = [
      { amount: 42.50,   category: 'Food',          description: 'Almoço restaurante',   daysAgo: 1  },
      { amount: 8.90,    category: 'Transport',      description: 'Uber para reunião',     daysAgo: 2  },
      { amount: 1850.00, category: 'Housing',        description: 'Aluguel',               daysAgo: 3  },
      { amount: 29.90,   category: 'Entertainment',  description: 'Netflix',               daysAgo: 5  },
      { amount: 120.00,  category: 'Health',         description: 'Farmácia',              daysAgo: 6  },
      { amount: 65.00,   category: 'Food',           description: 'Supermercado',          daysAgo: 8  },
      { amount: 15.00,   category: 'Transport',      description: 'Gasolina',              daysAgo: 10 },
      { amount: 199.90,  category: 'Shopping',       description: 'Camiseta loja',         daysAgo: 12 },
      { amount: 500.00,  category: 'Investment',     description: 'Aporte mensal',         daysAgo: 32 },
      { amount: 72.00,   category: 'Food',           description: 'Jantar fora',           daysAgo: 35 },
      { amount: 33.50,   category: 'Transport',      description: 'Táxi aeroporto',        daysAgo: 40 },
      { amount: 1850.00, category: 'Housing',        description: 'Aluguel',               daysAgo: 42 },
      { amount: 89.00,   category: 'Education',      description: 'Curso online',          daysAgo: 45 },
      { amount: 45.00,   category: 'Health',         description: 'Consulta médica',       daysAgo: 50 },
      { amount: 220.00,  category: 'Shopping',       description: 'Tênis esportivo',       daysAgo: 62 },
      { amount: 500.00,  category: 'Investment',     description: 'Aporte mensal',         daysAgo: 65 },
      { amount: 1850.00, category: 'Housing',        description: 'Aluguel',               daysAgo: 70 },
      { amount: 55.00,   category: 'Food',           description: 'Delivery pizza',        daysAgo: 72 },
      { amount: 18.00,   category: 'Entertainment',  description: 'Cinema',                daysAgo: 75 },
      { amount: 300.00,  category: 'Health',         description: 'Plano de saúde',        daysAgo: 80 },
    ];

    const list = seeds.map(s => ({
      id:          uid(),
      amount:      s.amount,
      category:    s.category,
      description: s.description,
      date:        ago(s.daysAgo),
      createdAt:   new Date(now.getTime() - s.daysAgo * 86400000).toISOString(),
      isSynced:    false,
    }));
    save(K.EXPENSES, list);

    // Sample budgets
    const mk = currentMonthKey();
    setBudget('__overall__', 4000, mk);
    setBudget('Food',      600,  mk);
    setBudget('Housing',   2000, mk);
    setBudget('Transport', 200,  mk);
    setBudget('Health',    300,  mk);
  }

  return {
    getExpenses, addExpense, deleteExpense, markSynced, getExpensesForMonth,
    getBudget, setBudget, getBudgetsForMonth, deleteBudget,
    getSyncQueue, removeSyncItem,
    today, currentMonthKey,
    seedIfNeeded, uid,
  };
})();
