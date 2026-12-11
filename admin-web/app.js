const STORE_KEY = 'neos.admin.preview.v1';
const pageTitles = {
  overview: 'ОБЗОР', servers: 'СЕРВЕРЫ', users: 'ПОЛЬЗОВАТЕЛИ',
  plans: 'ПОДПИСКИ', security: 'БЕЗОПАСНОСТЬ', settings: 'НАСТРОЙКИ API',
};
const demoData = {
  servers: [
    { id: 'eu-fra-01', name: 'NEOS · Frankfurt 01', country: 'Германия', code: 'DE', endpoint: 'fra-01.neos.example:51820', status: 'online', load: 31, ping: 24 },
    { id: 'nl-ams-01', name: 'NEOS · Amsterdam 01', country: 'Нидерланды', code: 'NL', endpoint: 'ams-01.neos.example:51820', status: 'online', load: 48, ping: 31 },
    { id: 'jp-tyo-01', name: 'NEOS · Tokyo 01', country: 'Япония', code: 'JP', endpoint: 'tyo-01.neos.example:51820', status: 'offline', load: 0, ping: null },
  ],
  users: [
    { id: 'usr-0001', name: 'Алексей Морозов', email: 'alexey@example.com', plan: 'НЕОСЬ PRO', devices: 2, state: 'active', created: '08.12.2026' },
    { id: 'usr-0002', name: 'Мария Орлова', email: 'maria@example.com', plan: 'НЕОСЬ CORE', devices: 1, state: 'active', created: '05.12.2026' },
    { id: 'usr-0003', name: 'Илья Волков', email: 'ilya@example.com', plan: '—', devices: 0, state: 'pending', created: '02.12.2026' },
  ],
  plans: [
    { name: 'НЕОСЬ CORE', price: '₽ 390', period: '/ месяц', description: 'Защищённый канал для ежедневного использования.', features: ['3 устройства', '10 локаций', 'WireGuard'] },
    { name: 'НЕОСЬ PRO', price: '₽ 790', period: '/ месяц', description: 'Расширенный доступ к сетевой инфраструктуре.', features: ['5 устройств', 'Все локации', 'Приоритетный узел'], featured: true },
    { name: 'НЕОСЬ PRIVATE', price: '₽ 1 490', period: '/ месяц', description: 'Персональный контур для повышенных требований.', features: ['10 устройств', 'Выделенный IP', 'Расширенная поддержка'] },
  ],
  activity: [
    { icon: '⌖', text: 'Узел <b>Frankfurt 01</b> добавлен в демонстрационный реестр', time: '10:42:16' },
    { icon: '◎', text: 'Пользователь <b>Алексей Морозов</b> подключил устройство', time: '09:18:03' },
    { icon: '◇', text: 'Активирован тариф <b>НЕОСЬ PRO</b>', time: 'ВЧЕРА · 21:06' },
  ],
};

function readData() {
  try {
    const saved = JSON.parse(localStorage.getItem(STORE_KEY));
    if (saved && Array.isArray(saved.servers) && Array.isArray(saved.users)) return saved;
  } catch (_) { /* Start with the visible demo dataset. */ }
  return structuredClone(demoData);
}

let state = readData();
let toastTimer;

function save() {
  localStorage.setItem(STORE_KEY, JSON.stringify(state));
  render();
}

function escapeHtml(value = '') {
  return String(value).replace(/[&<>"']/g, (char) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  })[char]);
}

function statusPill(status) {
  const online = status === 'online' || status === 'active';
  const label = status === 'online' ? 'В сети' : status === 'active' ? 'Активен' : status === 'pending' ? 'Ожидает' : 'Отключён';
  return `<span class="state-pill ${online ? '' : 'offline'}"><i class="status-dot ${online ? 'good' : ''}"></i>${label}</span>`;
}

function serverRow(server, overview = false) {
  const load = Math.max(0, Math.min(100, Number(server.load) || 0));
  return `<tr>
    <td><span class="server-name"><span class="server-glyph">⌖</span><span>${escapeHtml(server.name)}<small class="server-id">${escapeHtml(server.id)}</small></span></span></td>
    <td>${escapeHtml(server.country)} <span class="country-code">${escapeHtml(server.code)}</span></td>
    ${overview ? '' : `<td class="table-muted">${escapeHtml(server.endpoint)}</td>`}
    <td>${statusPill(server.status)}</td>
    <td><span class="load-cell"><span class="load-bar"><i style="width:${load}%"></i></span>${load}%</span></td>
    <td class="table-muted">${server.ping == null ? '—' : `${escapeHtml(server.ping)} мс`}</td>
    ${overview ? '' : '<td><button class="icon-button remove-server" data-id="' + escapeHtml(server.id) + '" title="Удалить запись" aria-label="Удалить запись">×</button></td>'}
  </tr>`;
}

function userRow(user) {
  const initials = user.name.split(/\s+/).slice(0, 2).map((part) => part[0] || '').join('').toUpperCase();
  return `<tr><td><span class="user-name"><span class="user-avatar">${escapeHtml(initials)}</span>${escapeHtml(user.name)}</span></td><td class="table-muted">${escapeHtml(user.email)}</td><td>${escapeHtml(user.plan)}</td><td class="table-muted">${escapeHtml(user.devices)} / 5</td><td>${statusPill(user.state)}</td><td class="table-muted">${escapeHtml(user.created)}</td></tr>`;
}

function render() {
  const online = state.servers.filter((server) => server.status === 'online').length;
  const activeUsers = state.users.filter((user) => user.state === 'active').length;
  document.querySelector('#metric-online').textContent = online;
  document.querySelector('#metric-total').textContent = state.servers.length;
  document.querySelector('#metric-sessions').textContent = '—';
  document.querySelector('#metric-users').textContent = state.users.length;
  document.querySelector('#metric-subs').textContent = activeUsers;
  document.querySelector('#metric-server-note').textContent = state.servers.length ? `${online} узлов доступны` : 'нет подключённых серверов';
  document.querySelector('#metric-user-note').textContent = `${state.users.length} демонстрационных записей`;
  document.querySelector('#nav-server-count').textContent = state.servers.length;
  document.querySelector('#nav-user-count').textContent = state.users.length;
  document.querySelector('#servers-total').textContent = state.servers.length;
  document.querySelector('#users-total').textContent = state.users.length;
  document.querySelector('#plan-active-count').textContent = activeUsers;

  const overviewRows = state.servers.slice(0, 4).map((server) => serverRow(server, true)).join('');
  document.querySelector('#overview-servers').innerHTML = overviewRows;
  document.querySelector('#overview-empty').classList.toggle('visible', state.servers.length === 0);
  const rows = state.servers.map((server) => serverRow(server)).join('');
  document.querySelector('#servers-table').innerHTML = rows;
  document.querySelector('#servers-empty').classList.toggle('visible', state.servers.length === 0);
  document.querySelector('#users-table').innerHTML = state.users.map(userRow).join('');
  document.querySelector('#users-empty').classList.toggle('visible', state.users.length === 0);
  document.querySelector('#plan-grid').innerHTML = state.plans.map((plan) => `<article class="plan-card ${plan.featured ? 'featured' : ''}">
    ${plan.featured ? '<span class="plan-badge">РЕКОМЕНДУЕМЫЙ</span>' : ''}<span class="plan-label">${escapeHtml(plan.name)}</span>
    <div class="plan-price">${escapeHtml(plan.price)}<small> ${escapeHtml(plan.period)}</small></div>
    <p class="plan-description">${escapeHtml(plan.description)}</p><div class="plan-features">${plan.features.map((feature) => `<span>${escapeHtml(feature)}</span>`).join('')}</div></article>`).join('');
  document.querySelector('#activity-list').innerHTML = state.activity?.length
    ? state.activity.map((item) => `<div class="activity-row"><span class="activity-glyph">${item.icon}</span><p>${item.text}<small>${escapeHtml(item.time)}</small></p></div>`).join('')
    : '<div class="activity-empty">Событий пока нет.</div>';
  applySearch();
}

function applySearch() {
  const serverTerm = (document.querySelector('#server-search')?.value || '').trim().toLowerCase();
  document.querySelectorAll('#servers-table tr').forEach((row) => {
    row.hidden = serverTerm && !row.textContent.toLowerCase().includes(serverTerm);
  });
  const userTerm = (document.querySelector('#user-search')?.value || '').trim().toLowerCase();
  document.querySelectorAll('#users-table tr').forEach((row) => {
    row.hidden = userTerm && !row.textContent.toLowerCase().includes(userTerm);
  });
}

function showToast(message) {
  const toast = document.querySelector('#toast');
  toast.textContent = message;
  toast.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toast.classList.remove('show'), 2600);
}

function openPage(page) {
  if (!pageTitles[page]) return;
  document.querySelectorAll('.page').forEach((section) => section.classList.toggle('active', section.id === `page-${page}`));
  document.querySelectorAll('.nav-item').forEach((button) => button.classList.toggle('active', button.dataset.page === page));
  document.querySelector('#top-title').textContent = pageTitles[page];
  location.hash = page;
}

document.querySelectorAll('.nav-item').forEach((button) => button.addEventListener('click', () => openPage(button.dataset.page)));
document.querySelectorAll('[data-go]').forEach((button) => button.addEventListener('click', () => openPage(button.dataset.go)));
document.querySelector('#server-search').addEventListener('input', applySearch);
document.querySelector('#user-search').addEventListener('input', applySearch);

document.querySelector('#add-server').addEventListener('click', () => document.querySelector('#server-dialog').showModal());
document.querySelector('#server-form').addEventListener('submit', (event) => {
  event.preventDefault();
  const form = new FormData(event.currentTarget);
  const server = {
    id: `local-${Date.now().toString(36)}`,
    name: String(form.get('name')).trim(),
    country: String(form.get('country')).trim(),
    code: String(form.get('code')).trim().toUpperCase(),
    endpoint: String(form.get('endpoint')).trim(),
    load: Number(form.get('load')) || 0,
    ping: form.get('ping') ? Number(form.get('ping')) : null,
    status: 'offline',
  };
  state.servers.unshift(server);
  state.activity.unshift({ icon: '⌖', text: `Узел <b>${escapeHtml(server.name)}</b> добавлен локально`, time: 'СЕЙЧАС' });
  save();
  event.currentTarget.reset();
  document.querySelector('#server-dialog').close();
  showToast('Демонстрационный узел добавлен в браузер.');
});

document.querySelector('#servers-table').addEventListener('click', (event) => {
  const button = event.target.closest('.remove-server');
  if (!button) return;
  state.servers = state.servers.filter((server) => server.id !== button.dataset.id);
  save();
  showToast('Локальная демонстрационная запись удалена.');
});

document.querySelector('#dismiss-banner').addEventListener('click', () => {
  document.querySelector('.demo-banner').remove();
  sessionStorage.setItem('neos.banner.dismissed', '1');
});
if (sessionStorage.getItem('neos.banner.dismissed') === '1') document.querySelector('.demo-banner').remove();

document.querySelector('#refresh-button').addEventListener('click', () => {
  state = readData();
  render();
  showToast('Локальный просмотр обновлён.');
});

document.querySelector('#copy-api-contract').addEventListener('click', async () => {
  const endpoints = [
    'GET /api/admin/overview', 'GET|POST|PATCH|DELETE /api/admin/servers',
    'GET|POST|PATCH /api/admin/users', 'GET|POST|PATCH /api/admin/plans',
    'GET /api/admin/subscriptions', 'GET /api/v1/servers',
    'GET /api/v1/servers/groups', 'GET /api/v1/subscription/plans',
    'POST /api/v1/vpn/config (per-user/device WireGuard config)',
  ].join('\n');
  try {
    await navigator.clipboard.writeText(endpoints);
    showToast('Список требуемых API скопирован.');
  } catch (_) {
    showToast('Браузер не разрешил копирование. Откройте README рядом с панелью.');
  }
});

const dateLabel = new Intl.DateTimeFormat('ru-RU', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
document.querySelector('#today-label').textContent = dateLabel.format(new Date()).toUpperCase();
const initialPage = location.hash.slice(1);
openPage(pageTitles[initialPage] ? initialPage : 'overview');
render();
