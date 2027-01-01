const inlineChecks=new Map();
const STORE_KEY = 'neos.admin.preview.v1';
const API_ORIGIN_KEY = 'neos.admin.api-origin.v1';
const SERVER_DRAFT_KEY = 'neos.admin.server-draft.v1';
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
    { icon: '⌖', text: 'Узел Frankfurt 01 добавлен в демонстрационный реестр', time: '10:42:16' },
    { icon: '◎', text: 'Пользователь Алексей Морозов подключил устройство', time: '09:18:03' },
    { icon: '◇', text: 'Активирован тариф НЕОСЬ PRO', time: 'ВЧЕРА · 21:06' },
  ],
};

function readData() {
  try {
    const saved = JSON.parse(localStorage.getItem(STORE_KEY));
    if (saved && Array.isArray(saved.servers) && Array.isArray(saved.users)) return saved;
  } catch (_) { /* Start with the visible demo dataset. */ }
  return structuredClone(demoData);
}

function readServerDraft() {
  try {
    const draft = JSON.parse(localStorage.getItem(SERVER_DRAFT_KEY));
    return draft && typeof draft === 'object' && !Array.isArray(draft) ? draft : null;
  } catch (_) {
    return null;
  }
}

function writeServerDraft(formElement) {
  const form = new FormData(formElement);
  const fields = ['name', 'country', 'code', 'endpoint', 'load', 'ping', 'host', 'sshPort', 'wgPort', 'username', 'installMode', 'portMode', 'awgPort'];
  const draft = Object.fromEntries(fields.map((field) => [field, String(form.get(field) ?? '')]));
  draft.wgPort = formElement.elements.wgPort.value;
  draft.awgPort = formElement.elements.awgPort.value;
  localStorage.setItem(SERVER_DRAFT_KEY, JSON.stringify(draft));
}

function clearServerDraft() {
  localStorage.removeItem(SERVER_DRAFT_KEY);
}

let state = readData();
let toastTimer;
let apiOrigin = location.protocol === 'https:'
  ? location.origin
  : (localStorage.getItem(API_ORIGIN_KEY) || '');
let apiToken = null;
let liveMode = false;
let liveOverview = null;
let wireguardStatus = null;
let sshFingerprint = null;
let editingServerId = null;
let activeDeviceServer = null;
let revokingPeer = null;
let assigningPeerOwner = null;
let listedPeers = [];
let generatedProfile = null;

async function apiRequest(path, { method = 'GET', body } = {}) {
  if (!apiOrigin || !apiToken) throw new Error('Сначала войдите в API.');
  const requestBody = body === undefined ? undefined : JSON.stringify(body);
  if (body && typeof body === 'object' && typeof body.password === 'string') body.password = '';
  const response = await fetch(`${apiOrigin}/api${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${apiToken}`,
      ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
    },
    body: requestBody,
    cache: 'no-store',
    credentials: 'same-origin',
  });
  const payload = await response.json().catch(() => ({}));
  if (response.status === 401 && path !== '/admin/logout') {
    returnToPreview();
    const loginDialog = document.querySelector('#admin-login-dialog');
    if (!loginDialog.open) loginDialog.showModal();
  }
  if (!response.ok) throw new Error(payload.error?.message || `Ошибка API (${response.status}).`);
  return payload.data;
}

function updateEnvironment() {
  document.querySelector('#android-row').hidden = !liveMode;
  const pill = document.querySelector('#environment-pill');
  pill.textContent = liveMode ? 'ЗАЩИЩЁННЫЙ API' : 'ПРЕДПРОСМОТР';
  pill.classList.toggle('live', liveMode);
  document.querySelector('.demo-banner')?.classList.toggle('is-hidden', liveMode);
  document.querySelector('#logout-button').hidden = !liveMode;
  document.querySelector('.org-state b').textContent = liveMode ? 'API' : 'LOCAL';
  document.querySelector('#api-state').value = liveMode ? `Подключено · ${apiOrigin}` : 'Демо — API не подключён';
  document.querySelector('#api-status-tag').textContent = liveMode ? 'ПОДКЛЮЧЕНО' : 'ДЕМО-РЕЖИМ';
  document.querySelector('#api-status-tag').classList.toggle('good-tag', liveMode);
  document.querySelector('#api-status-tag').classList.toggle('warn', !liveMode);
  document.querySelector('#api-help').textContent = liveMode
    ? 'API отвечает. Данные панели загружаются с backend.'
    : 'Для live-режима нужен HTTPS. Панель и API используют один адрес.';
  document.querySelector('#security-auth-title').textContent = liveMode ? 'Авторизация администратора активна' : 'Авторизация не подключена';
  document.querySelector('#security-auth-copy').textContent = liveMode
    ? 'Вход защищён временным токеном; он хранится только до закрытия страницы.'
    : 'Панель сейчас работает как локальный предпросмотр без входа. Для live-режима требуется backend с HTTPS и авторизацией администратора.';
  document.querySelector('#security-auth-tag').textContent = liveMode ? 'ЗАЩИЩЁННЫЙ СЕАНС' : 'ТРЕБУЕТСЯ BACKEND';
  document.querySelector('#security-auth-tag').classList.toggle('good-tag', liveMode);
  document.querySelector('#security-auth-tag').classList.toggle('warn', !liveMode);
  document.querySelector('#server-mode-note').lastChild.textContent = liveMode
    ? 'Для нового VPS доступна автоматическая установка WireGuard и AmneziaWG 3.1. Пароль не сохраняется.'
    : 'Демо-записи не создают VPN-туннели. Для настройки настоящего VPS подключите защищённый API.';
  updateServerFormMode();
}

function updateServerFormMode() {
  const formElement = document.querySelector('#server-form');
  if (!formElement) return;
  formElement.querySelectorAll('[data-live-only]').forEach((element) => {
    if (element.id !== 'fingerprint-confirm-wrap') element.hidden = !liveMode;
  });
  formElement.querySelectorAll('[data-demo-only]').forEach((element) => { element.hidden = liveMode; });
  for(const field of ['name','country','code'])formElement.elements[field].required=!liveMode;
  document.querySelector('#server-options').open=!liveMode;
  formElement.elements.endpoint.required = !liveMode;
  formElement.elements.load.required = !liveMode;
  formElement.elements.host.required = liveMode;
  formElement.elements.username.required = liveMode;
  formElement.elements.password.required = liveMode;
  document.querySelector('#save-server').textContent = liveMode ? 'Настроить VPS' : 'Сохранить узел';
  document.querySelector('#server-dialog-note').textContent = liveMode
    ? 'Поддерживаются чистые Ubuntu 22.04/24.04 и Debian 12/13. После установки откройте указанный UDP-порт в панели VPS-провайдера. Пароль используется один раз и стирается после запроса.'
    : 'В демо-режиме запись останется только в браузере и не настроит VPN-сервер.';
  updateVpnOptions();
  updateProvisionButton();
}

let installingVpn = false;
function updateVpnOptions() {
  const form = document.querySelector('#server-form');
  const dual = form.elements.installMode.value === 'both';
  const manual = liveMode && form.elements.portMode.value === 'manual';
  document.querySelector('#vpn-port-fields').hidden = !manual;
  document.querySelector('#awg-port-field').hidden = !dual;
  form.elements.wgPort.required = manual;
  form.elements.wgPort.disabled = !manual;
  form.elements.awgPort.required = manual && dual;
  form.elements.awgPort.disabled = !manual || !dual;
  if (!liveMode || installingVpn) return;
  const ports = manual ? 'Проверьте выбранные UDP-порты.' :
    'WG 28761' + (dual ? ' · AWG 5858' : '') + '. Занятые порты заменим свободными.';
  document.querySelector('#server-dialog-note').textContent =
    'Для чистого VPS с Ubuntu 22.04/24.04 или Debian 12/13. ' + ports +
    (dual ? ' Требуется TUN. На серверах с контейнерами установка остановится.' : '') +
    ' По умолчанию root, SSH 22. Пароль используется один раз. Для дальнейшей работы будет установлен отдельный ключ с доступом только к управлению VPN.';
}

function updateProvisionButton() {
  const button = document.querySelector('#save-server');
  if (!button) return;
  const formElement = document.querySelector('#server-form');
  const fingerprintConfirmed = Boolean(formElement.elements.fingerprintConfirmed?.checked);
  const installConfirmed = Boolean(formElement.elements.installConfirmed?.checked);
  button.disabled = installingVpn || liveMode && !(sshFingerprint && fingerprintConfirmed && installConfirmed);
}

async function loadLiveData() {
  const session = apiToken;
  const [overview, servers, directory, plans, activity, wg] = await Promise.all([
    apiRequest('/admin/overview'),
    apiRequest('/admin/servers'),
    apiRequest('/admin/users?include=unassigned'),
    apiRequest('/admin/plans'),
    apiRequest('/admin/activity'),
    apiRequest('/admin/wireguard/status'),
  ]);
  if (!session || session !== apiToken) return;
  const {users,unassigned,checkedAt,unknown} = normalizeDirectory(directory);
  liveOverview = overview;
  wireguardStatus = wg;
  state = { servers, users, unassigned, plans, activity, checkedAt, unknown };
  liveMode = true;
  updateEnvironment();
  render();
}

function returnToPreview() {
  document.querySelector('#android-dialog')?.close();
  document.querySelector('#ios-dialog')?.close();
  document.querySelector('#windows-dialog')?.close();
  inlineChecks.clear();
  if (sendDialog.open) sendDialog.close();
  apiToken = null;
  liveMode = false;
  liveOverview = null;
  wireguardStatus = null;
  state = readData();
  updateEnvironment();
  render();
}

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
  const online = status === 'online' || status === 'active' || status === 'configured';
  const label = status === 'configured' ? 'Настроен' : status === 'online' ? 'В сети' : status === 'active' ? 'Активен' : status === 'pending' ? 'Ожидает регистрации' : status === 'maintenance' ? 'Обслуживание' : status === 'disabled' ? 'Отключён' : status === 'offline' ? 'Не в сети' : 'Отключён';
  return `<span class="state-pill ${online ? '' : 'offline'}"><i class="status-dot ${online ? 'good' : ''}"></i>${label}</span>`;
}

function serverRow(server, overview = false) {
  const load = Math.max(0, Math.min(100, Number(server.load) || 0));
  return `<tr>
    <td><span class="server-name"><span class="server-glyph">⌖</span><span>${escapeHtml(server.name)}<small class="server-id">${escapeHtml(server.id)}</small></span></span></td>
    <td>${escapeHtml(server.country)} <span class="country-code">${escapeHtml(server.code)}</span></td>
    ${overview ? '' : `<td class="table-muted">${escapeHtml(server.endpoint)}${server.awg_port ? '<br>AWG · UDP '+escapeHtml(String(server.awg_port)) : ''}</td>`}
    <td>${statusPill(server.provisioned_at ? 'configured' : server.status)}</td>
    <td><span class="load-cell"><span class="load-bar"><i style="width:${load}%"></i></span>${load}%</span></td>
    <td class="table-muted">${server.ping == null ? '—' : `${escapeHtml(server.ping)} мс`}</td>
    ${overview ? '' : '<td><div class="server-actions">' + (liveMode && server.provisioned_at ? '<button class="icon-button manage-devices" data-id="' + escapeHtml(server.id) + '" title="Устройства и профили" aria-label="Устройства и профили">⌁</button>' : '') + '<button class="icon-button edit-server" data-id="' + escapeHtml(server.id) + '" title="Редактировать сервер" aria-label="Редактировать сервер">✎</button><button class="icon-button remove-server" data-id="' + escapeHtml(server.id) + '" title="Удалить запись" aria-label="Удалить запись">×</button></div></td>'}
  </tr>`;
}

function phoneLabel(phone) {
  const hint = phone.id.slice(0,8).toUpperCase();
  return phone.label.endsWith(hint) ? phone.label : phone.label + ' · ' + hint;
}
const localScanTime = new Intl.DateTimeFormat('ru-RU', {
  year:'numeric', month:'2-digit', day:'2-digit', hour:'2-digit', minute:'2-digit',
  second:'2-digit', timeZoneName:'short'
});
function userDetails(user) {
  const phones = user.phones || [];
  const scans = user.activations || [];
  const origin = {qr:'QR', email:'по почте', code:'по коду'};
  const devices = phones.map(phone => `<span>${escapeHtml(phoneLabel(phone))} · ${origin[phone.origin] || 'НЕОСЬ'}</span>`).join('');
  const send = liveMode && phones.length && user.state !== 'disabled'
    ? `<button class="text-action send-phone" data-send-user="${escapeHtml(user.id)}" type="button">Отправить профиль на телефон или ПК</button>` : '';
  const history = scans.map(scan => {
    const place = [scan.country, scan.city].filter(Boolean).join(', ') || 'Место не определено';
    return `<div class="qr-event"><strong>${escapeHtml(place)}</strong><span>${escapeHtml(localScanTime.format(scan.scanned_at))}</span><span>${escapeHtml(scan.client)} · ${escapeHtml(scan.device)}</span><span>Сервер · ${escapeHtml(scan.server_name)}</span><span>Профиль · ${escapeHtml(scan.profile)}</span></div>`;
  }).join('');
  return `${devices ? '<div class="phone-list">'+devices+'</div>' : ''}${send}${history ? `<details class="qr-history" data-history="${escapeHtml(user.id)}"><summary>Активации QR · ${scans.length}</summary>${history}</details>` : ''}`;
}

function presenceLabel(peer) {
  const online=peer.connection_state==='recent';
  const label=online?'● В сети':peer.connection_state==='unknown'?'Нет данных':peer.connection_state==='never'?'Ещё не подключался':'Не в сети';
  return peer.status==='active' ? `<span class="vpn-user-state ${online?'recent':'quiet'}">${label}</span>` : '';
}
function deliveryLabel(peer) {
  if (peer.revocation_queued && peer.status==='active') return '<span class="delivery-status">Ожидает отзыва · профиль снят с выдачи, узел ещё не подтвердил отключение</span>';
  if (peer.source === 'iphone' && peer.status === 'revoked') return '<span class="delivery-status">Доступ отозван · профиль недоступен на устройстве</span>';
  if (peer.source !== 'iphone' || peer.status !== 'active' || !peer.phone_assigned) return '';
  const time = peer.phone_received;
  const message = Number.isFinite(time) && time > 0
    ? 'Получено на устройстве · ' + localScanTime.format(time)
    : 'Ожидает получения · обновите список в НЕОСЬ';
  return '<span class="delivery-status">' + escapeHtml(message) + '</span>';
}
function profileInfo(peer) {
  const kind = peer.device_type === 'router' ? 'Роутер' : peer.source === 'qr' ? 'QR' : peer.source === 'iphone' ? 'НЕОСЬ' : 'Профиль';
  const protocol = peer.protocol === 'awg' ? 'AmneziaWG' : 'WireGuard';
  const status = peer.status === 'revoked' ? 'Отозван' : peer.status === 'pending' ? 'Создаётся' : 'Активен';
  return `<div class="phone-list"><strong>${escapeHtml(peer.name)} · ${status}</strong><span>${kind} · ${protocol} · ${escapeHtml(peer.server_name || '—')}</span><span>${escapeHtml(peer.address || '—')}</span>${deliveryLabel(peer)}${presenceLabel(peer)}</div>`;
}

function standalone(peer,ownerId=null){
  return {id:ownerId?'owned:'+ownerId+':'+peer.id:'peer:'+peer.id,ownerId,peerId:peer.id,name:peer.name,email:peer.server_name||'Без владельца',profiles:[peer]};
}
function personById(id){
  if(id.startsWith('owned:')){
    const [,ownerId,peerId]=id.split(':');
    const peer=state.users.find(u=>u.id===ownerId)?.profiles?.find(p=>p.id===peerId);
    return peer?standalone(peer,ownerId):null;
  }
  const peer=(state.unassigned||[]).find(p=>'peer:'+p.id===id);
  return peer?standalone(peer):state.users.find(u=>u.id===id);
}
function unassignedRow(peer) {
  const active = peer.status === 'active';
  const action = active ? `<button class="text-action" type="button" data-unassigned="${escapeHtml(peer.id)}">Назначить владельца</button>` : '';
  const status = active && peer.can_claim ? 'Ожидает активации QR' : 'Без почты';
  const seen = peer.last_handshake_at ? new Date(peer.last_handshake_at).toLocaleString('ru-RU') : 'Нет данных';
  return `<tr data-online="${peer.connection_state==='recent'}"><td>${personControls(standalone(peer))}<strong>${escapeHtml(peer.name)}</strong><small class="server-id">${status}</small>${action}</td><td>${profileInfo(peer)}</td><td>—</td><td>${active ? 1 : 0}</td><td>Без владельца</td><td>${escapeHtml(seen)}</td><td>${escapeHtml(new Date(peer.created_at).toLocaleDateString('ru-RU'))}</td></tr>`;
}

function userRow(user) {
  const initials = user.name.split(/\s+/).slice(0, 2).map((part) => part[0] || '').join('').toUpperCase();
  const created = user.created || (user.created_at ? new Date(user.created_at).toLocaleDateString('ru-RU') : '—');
  const qrProfiles = Number(user.qr_profiles) || 0;
  const connectionLabels = {
    recent: '● В сети',
    previous: 'Не в сети',
    never: 'Ещё не подключался',
    no_device: 'Нет активного профиля',
    unknown: 'Нет данных',
  };
  const lastActivity = user.last_handshake_at && Number.isFinite(Date.parse(user.last_handshake_at))
    ? new Date(user.last_handshake_at).toLocaleString('ru-RU')
    : '';
  const connectionState = user.connection_state || 'no_device';
  const connectionClass = connectionState === 'recent' ? 'recent' : connectionState === 'previous' ? 'previous' : 'quiet';
  return `<tr data-online="${connectionState==='recent'}"><td>${personControls(user)}<span class="user-name"><span class="user-avatar">${escapeHtml(initials)}</span>${escapeHtml(user.name)}</span></td><td class="table-muted">${escapeHtml(user.email)}${userDetails(user)}${(user.profiles || []).map(peer=>`<div class="owned-profile">${personControls(standalone(peer,user.id))}${profileInfo(peer)}</div>`).join('')}${qrProfiles ? `<small class="server-id qr-user-mark">QR-профилей: ${qrProfiles}</small>` : ''}</td><td>${escapeHtml(user.plan)}</td><td class="table-muted">${escapeHtml(user.active_devices ?? user.devices)}</td><td>${user.state === 'pending' && user.phones?.length ? '<span class="state-pill">Телефон привязан</span>' : statusPill(user.state)}</td><td><span class="vpn-user-state ${connectionClass}">${escapeHtml(connectionLabels[connectionState] || connectionLabels.unknown)}</span>${lastActivity ? `<small class="server-id">Обмен ключами · ${escapeHtml(lastActivity)}</small>` : ''}</td><td class="table-muted">${escapeHtml(created)}</td></tr>`;
}

function render() {
  const online = state.servers.filter((server) => server.status === 'online').length;
  const configured = state.servers.filter((server) => Boolean(server.provisioned_at)).length;
  const activeUsers = state.users.filter((user) => user.state === 'active').length;
  document.querySelector('#metric-server-heading').textContent = liveMode ? 'НАСТРОЕННЫЕ УЗЛЫ' : 'СЕРВЕРЫ В СЕТИ';
  document.querySelector('#metric-online').textContent = liveMode ? configured : online;
  document.querySelector('#metric-total').textContent = state.servers.length;
  document.querySelector('#metric-sessions').textContent = liveOverview?.activeSessions ?? (liveMode ? '—' : '0');
  document.querySelector('#metric-users').textContent = state.users.length;
  document.querySelector('#metric-subs').textContent = liveOverview?.activeSubscriptions ?? (liveMode ? '—' : activeUsers);
  document.querySelector('#metric-server-note').textContent = liveMode
    ? (configured ? 'мониторинг доступности не подключён' : 'нет настроенных узлов')
    : (state.servers.length ? `${online} узлов доступны` : 'нет подключённых серверов');
  document.querySelector('#metric-user-note').textContent = liveMode ? 'учётные записи в базе API' : `${state.users.length} демонстрационных записей`;
  document.querySelector('#nav-server-count').textContent = state.servers.length;
  document.querySelector('#nav-user-count').textContent = state.users.length;
  document.querySelector('#servers-total').textContent = state.servers.length;
  document.querySelector('#users-total').textContent = state.users.length;
  document.querySelector('#network-empty').classList.toggle('visible', liveMode ? !wireguardStatus?.connected : state.servers.length === 0);
  document.querySelector('#network-empty strong').textContent = liveMode
    ? (wireguardStatus?.configuredServers ? 'WireGuard установлен на VPS' : 'Сервер WireGuard не настроен')
    : 'Карта ожидает подключения';
  document.querySelector('#network-empty span').textContent = liveMode
    ? (wireguardStatus?.message || 'Реестр сервера доступен, состояние туннеля пока неизвестно.')
    : 'Добавьте сервер или укажите API.';
  document.querySelector('#plan-active-count').textContent = liveOverview?.activeSubscriptions ?? activeUsers;

  const overviewRows = state.servers.slice(0, 4).map((server) => serverRow(server, true)).join('');
  document.querySelector('#overview-servers').innerHTML = overviewRows;
  document.querySelector('#overview-empty').classList.toggle('visible', state.servers.length === 0);
  const rows = state.servers.map((server) => serverRow(server)).join('');
  document.querySelector('#servers-table').innerHTML = rows;
  document.querySelector('#servers-empty').classList.toggle('visible', state.servers.length === 0);
  const expanded = new Set(Array.from(document.querySelectorAll('.qr-history[open]'), item => item.dataset.history));
  const waiting = liveMode ? state.unassigned || [] : [];
  const total = state.users.length + waiting.length;
  const onlineUsers=state.users.filter(u=>u.connection_state==='recent').length;
  const onlineOther=waiting.filter(p=>p.connection_state==='recent').length;
  document.querySelector('#online-total').textContent=liveMode ? 'В сети · '+ onlineUsers +' из '+state.users.length+' аккаунтов' + (onlineOther?' · без владельца '+onlineOther:'') : 'Предпросмотр';
  showChecked(state);
  document.querySelector('#users-total').textContent = total;
  document.querySelector('#nav-user-count').textContent = total;
  document.querySelector('#metric-users').textContent = total;
  const counts = 'Аккаунтов ' + state.users.length + ' · Без владельца ' + waiting.length;
  document.querySelector('#directory-counts').textContent = counts;
  if (liveMode) document.querySelector('#metric-user-note').textContent = counts;
  document.querySelector('#users-table').innerHTML = state.users.map(userRow).join('') + waiting.map(unassignedRow).join('');
  for (const item of document.querySelectorAll('.qr-history')) item.open = expanded.has(item.dataset.history);
  document.querySelector('#users-empty').classList.toggle('visible', total === 0);
  document.querySelector('#users-empty').textContent = liveMode
    ? 'После ввода почты в НЕОСЬ пользователь появится здесь. Можно также указать владельца при выдаче профиля.'
    : 'В демо-режиме показаны примеры. Для реального списка подключите API и зарегистрируйте аккаунт в НЕОСЬ.';
  document.querySelector('#plan-grid').innerHTML = state.plans.map((plan) => `<article class="plan-card ${plan.featured ? 'featured' : ''}">
    ${plan.featured ? '<span class="plan-badge">РЕКОМЕНДУЕМЫЙ</span>' : ''}<span class="plan-label">${escapeHtml(plan.name)}</span>
    <div class="plan-price">${escapeHtml(plan.price)}<small> ${escapeHtml(plan.period)}</small></div>
    <p class="plan-description">${escapeHtml(plan.description)}</p><div class="plan-features">${plan.features.map((feature) => `<span>${escapeHtml(feature)}</span>`).join('')}</div></article>`).join('');
  document.querySelector('#activity-list').innerHTML = state.activity?.length
    ? state.activity.map((item) => {
      const time = item.time && item.time.includes('T') ? new Date(item.time).toLocaleString('ru-RU') : item.time;
      return `<div class="activity-row"><span class="activity-glyph">${escapeHtml(item.icon || '◇')}</span><p>${escapeHtml(item.text)}<small>${escapeHtml(time)}</small></p></div>`;
    }).join('')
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
    row.hidden = (document.querySelector('#online-only').checked && row.dataset.online !== 'true') ||
      !row.textContent.toLowerCase().includes(userTerm);
  });
}

function showToast(message) {
  const toast = document.querySelector('#toast');
  toast.textContent = message;
  toast.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toast.classList.remove('show'), 2600);
}

function normalizeDirectory(data) {
  // Support the older API while the server and cached admin assets update.
  return Array.isArray(data) ? {users:data,unassigned:[]} : data;
}

function showChecked(data) {
  document.querySelector('#directory-status').textContent = data.checkedAt ?
    'Проверено в '+new Date(data.checkedAt).toLocaleTimeString('ru-RU')+(data.unknown?' · без данных по профилям: '+data.unknown:'') :
    'Статус VPN не проверен.';
}
document.querySelector('#online-only').addEventListener('change',applySearch);
let loadingPeople = false;
async function refreshPeople() {
  if (!liveMode || loadingPeople || document.hidden || document.querySelector('dialog[open]') ||
      !document.querySelector('#page-users').classList.contains('active')) return;
  const session = apiToken;
  const snapshot = state;
  loadingPeople = true;
  try {
    const data = normalizeDirectory(await apiRequest('/admin/users?include=unassigned'));
    if (session !== apiToken || state !== snapshot || !liveMode) return;
    if (JSON.stringify([state.users,state.unassigned]) !== JSON.stringify([data.users,data.unassigned])) {
      Object.assign(state,data);
      render();
    }
    state.checkedAt=data.checkedAt;
    state.unknown=data.unknown;
    showChecked(data);
  } catch {
    if(session!==apiToken || state!==snapshot || !liveMode) return;
    for(const entry of [...state.users,...(state.unassigned||[])]) {
      if(entry.connection_state==='recent') entry.connection_state='unknown';
      for(const profile of entry.profiles||[]) if(profile.status==='active') profile.connection_state='unknown';
    }
    state.checkedAt=null;
    render();
    document.querySelector('#online-total').textContent='Статус недоступен';
    document.querySelector('#directory-status').textContent = 'Обновление не удалось. Повторяем подключение…';
  } finally {
    loadingPeople = false;
  }
}
setInterval(refreshPeople, 8000);
document.addEventListener('visibilitychange', refreshPeople);

const newUserDialog = document.querySelector('#new-user-dialog');
const newUserForm = document.querySelector('#new-user-form');
const userError = document.querySelector('#new-user-error');
document.querySelector('#add-user').onclick = () => {
  if (!liveMode) return document.querySelector('#admin-login-dialog').showModal();
  newUserForm.reset();
  userError.textContent = '';
  newUserDialog.showModal();
};
for (const close of newUserDialog.querySelectorAll('[data-close-user]')) {
  close.onclick = () => newUserDialog.close();
}
newUserDialog.addEventListener('close', () => newUserForm.reset());
newUserForm.addEventListener('submit', async event => {
  event.preventDefault();
  const submit = newUserForm.querySelector('[type=submit]');
  if (!liveMode || submit.disabled || !newUserForm.reportValidity()) return;
  submit.disabled = true;
  userError.textContent = '';
  try {
    await apiRequest('/admin/users', {method:'POST',body:{
      ownerName:newUserForm.elements.ownerName.value.trim(),
      ownerEmail:newUserForm.elements.ownerEmail.value.trim()
    }});
    newUserDialog.close();
    document.querySelector('#user-search').value = '';
    showToast('Пользователь добавлен');
    await loadLiveData().catch(() => showToast('Пользователь сохранён. Обновите список.'));
  } catch (error) {
    userError.textContent = error.message;
  } finally { submit.disabled = false; }
});

function issuePassword(form,server) {
  const field = form.elements.password;
  const automatic = server?.automaticIssue === true;
  field.value = '';
  field.disabled = automatic;
  field.required = !automatic;
  field.closest('label').hidden = automatic;
  field.closest('label').style.display = automatic ? 'none' : '';
}
const sendDialog = document.querySelector('#send-user-dialog');
const sendForm = document.querySelector('#send-user-form');
const sendError = document.querySelector('#send-user-error');
const sendButton = sendForm.querySelector('button[type="submit"]');
function setChoices(field, list, hint, label) {
  field.replaceChildren(new Option(hint,''));
  for (const item of list) field.add(new Option(label(item),item.id));
  if (list.length === 1) field.value = list[0].id;
}
document.querySelector('#users-table').addEventListener('click', event => {
  const button = event.target.closest('[data-send-user]');
  if (!button || !liveMode || sendButton.disabled) return;
  const user = state.users.find(item => item.id === button.dataset.sendUser);
  if (!user?.phones?.length || user.state === 'disabled') return;
  const servers = state.servers.filter(item => item.provisioned_at && item.status === 'online');
  if (!servers.length) return showToast('Сначала настройте сервер WireGuard и включите его.');
  sendForm.reset();
  sendError.textContent = '';
  document.querySelector('#send-user-address').textContent = user.name + ' · ' + user.email;
  setChoices(sendForm.elements.phoneId, user.phones, 'Выберите устройство', phoneLabel);
  setChoices(sendForm.elements.serverId, servers, 'Выберите сервер', item => item.name);
  let suggestedName = '';
  const suggestName = () => {
    const field = sendForm.elements.profile;
    if (field.value && field.value !== suggestedName) return;
    const prefix = sendForm.elements.deliveryType.value === 'awg-iphone' ? 'AWG' : 'WG';
    suggestedName = ('НЕОСЬ · ' + prefix + ' · ' + user.name).slice(0,60);
    field.value = suggestedName;
  };
  sendForm.elements.deliveryType.onchange = suggestName;
  suggestName();
  sendForm.elements.serverId.onchange = () => issuePassword(sendForm, servers.find(s=>s.id===sendForm.elements.serverId.value));
  sendForm.elements.serverId.onchange();
  sendDialog.showModal();
});
for (const button of sendDialog.querySelectorAll('[data-close-send]')) {
  button.onclick = () => { if (!sendButton.disabled) sendDialog.close(); };
}
sendDialog.addEventListener('cancel', event => { if (sendButton.disabled) event.preventDefault(); });
sendDialog.addEventListener('close', () => {
  sendForm.reset();
  sendForm.elements.password.value = '';
  sendForm.elements.phoneId.replaceChildren();
  sendForm.elements.serverId.replaceChildren();
  document.querySelector('#send-user-address').textContent = '';
  sendError.textContent = '';
});
sendForm.addEventListener('submit',async event => {
  event.preventDefault();
  if (!liveMode || sendButton.disabled || !sendForm.reportValidity()) return;
  const fields = sendForm.elements;
  const path = '/admin/servers/' + encodeURIComponent(fields.serverId.value) + '/peers';
  const body = {deviceType:fields.deliveryType.value, phoneId:fields.phoneId.value, name:fields.profile.value.trim(), password:fields.password.disabled?undefined:fields.password.value};
  fields.password.value = '';
  sendButton.disabled = true;
  sendButton.textContent = 'Отправляем…';
  sendError.textContent = '';
  try {
    await apiRequest(path,{method:'POST',body});
    sendDialog.close();
    showToast('Ожидает получения. На ПК нажмите «Обновить», на телефоне обновите профили VPN.');
    loadLiveData().catch(() => {});
  } catch (error) {
    sendError.textContent = error.message || 'Не удалось отправить профиль.';
  } finally {
    body.password = '';
    sendButton.disabled = false;
    sendButton.textContent = 'Отправить';
  }
});
document.querySelector('#users-table').addEventListener('click', event => {
  const button = event.target.closest('[data-unassigned]');
  if (!button || !liveMode) return;
  const peer = state.unassigned?.find(row => row.id === button.dataset.unassigned);
  if (!peer) return;
  assigningPeerOwner = {id:peer.id,serverId:peer.server_id};
  document.querySelector('#assign-peer-owner-note').textContent = 'Устройство «' + peer.name + '» · ' + peer.server_name;
  document.querySelector('#assign-peer-owner-form').reset();
  document.querySelector('#assign-peer-owner-dialog').showModal();
});

function openPage(page) {
  if (!pageTitles[page]) return;
  document.querySelectorAll('.page').forEach((section) => section.classList.toggle('active', section.id === `page-${page}`));
  document.querySelectorAll('.nav-item').forEach((button) => button.classList.toggle('active', button.dataset.page === page));
  document.querySelector('#top-title').textContent = pageTitles[page];
  location.hash = page;
  if (page === 'users') refreshPeople();
}

document.querySelectorAll('.nav-item').forEach((button) => button.addEventListener('click', () => openPage(button.dataset.page)));
document.querySelectorAll('[data-go]').forEach((button) => button.addEventListener('click', () => openPage(button.dataset.go)));
document.querySelector('#server-search').addEventListener('input', applySearch);
document.querySelector('#user-search').addEventListener('input', applySearch);

document.querySelector('#api-url').value = apiOrigin;
document.querySelector('#save-api-url').addEventListener('click', () => {
  try {
    const entered = new URL(document.querySelector('#api-url').value.trim());
    const localHttp = ['localhost', '127.0.0.1'].includes(entered.hostname) && entered.protocol === 'http:';
    if (entered.protocol !== 'https:' && !localHttp) throw new Error('Для подключения нужен HTTPS.');
    if (location.protocol === 'file:' || entered.origin !== location.origin) {
      throw new Error('Откройте панель и API по одному HTTPS-адресу.');
    }
    apiOrigin = entered.origin;
    localStorage.setItem(API_ORIGIN_KEY, apiOrigin);
    document.querySelector('#admin-login-form').reset();
    document.querySelector('#login-error').textContent = '';
    document.querySelector('#admin-login-dialog').showModal();
  } catch (error) {
    showToast(error.message || 'Проверьте адрес API.');
  }
});

document.querySelector('#clear-api-url').addEventListener('click', () => {
  if (liveMode) apiRequest('/admin/logout', { method: 'POST' }).catch(() => {});
  localStorage.removeItem(API_ORIGIN_KEY);
  apiOrigin = '';
  document.querySelector('#api-url').value = '';
  document.querySelector('#admin-login-dialog').close();
  returnToPreview();
  showToast('Панель переключена в режим предпросмотра.');
});

document.querySelector('#admin-login-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const formElement = event.currentTarget;
  const form = new FormData(formElement);
  const errorLabel = document.querySelector('#login-error');
  errorLabel.textContent = '';
  try {
    const response = await fetch(`${apiOrigin}/api/admin/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: form.get('email'), password: form.get('password') }),
      cache: 'no-store',
      credentials: 'same-origin',
    });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(payload.error?.message || 'Не удалось войти.');
    apiToken = payload.data.token;
    await loadLiveData();
    document.querySelector('#admin-login-dialog').close();
    formElement.reset();
    showToast('Подключено к защищённому API.');
  } catch (error) {
    apiToken = null;
    errorLabel.textContent = error.message || 'Не удалось подключиться к API.';
  }
});

document.querySelector('#stay-demo').addEventListener('click', () => document.querySelector('#admin-login-dialog').close());
document.querySelector('#close-login').addEventListener('click', () => document.querySelector('#admin-login-dialog').close());

document.querySelector('#add-server').addEventListener('click', () => {
  const formElement = document.querySelector('#server-form');
  formElement.reset();
  sshFingerprint = null;
  document.querySelector('#ssh-probe-result').textContent = '';
  document.querySelector('#fingerprint-confirm-wrap').hidden = true;
  updateServerFormMode();
  const draft = readServerDraft();
  if (draft) {
    for (const field of ['name', 'country', 'code', 'endpoint', 'load', 'ping', 'host', 'sshPort', 'wgPort', 'username', 'installMode', 'portMode', 'awgPort']) {
      if (draft[field] !== undefined && formElement.elements[field]) formElement.elements[field].value = draft[field];
    }
    document.querySelector('#server-options').open=true;
    document.querySelector('#server-draft-status').hidden = false;
  } else {
    document.querySelector('#server-draft-status').hidden = true;
  }
  updateVpnOptions();
  document.querySelector('#server-dialog').showModal();
});

document.querySelector('#cancel-server').addEventListener('click', () => document.querySelector('#server-dialog').close());
document.querySelector('#close-server-dialog').addEventListener('click', () => document.querySelector('#server-dialog').close());
document.querySelector('#save-server-draft').addEventListener('click', () => {
  try {
    writeServerDraft(document.querySelector('#server-form'));
    document.querySelector('#server-dialog').close();
    showToast('Черновик сохранён в этом браузере. Сервер не добавлен.');
  } catch (_) {
    showToast('Не удалось сохранить черновик в этом браузере.');
  }
});
document.querySelector('#clear-server-draft').addEventListener('click', () => {
  clearServerDraft();
  document.querySelector('#server-draft-status').hidden = true;
  showToast('Черновик удалён.');
});

for (const name of ['installMode','portMode','wgPort','awgPort']) {
  document.querySelector('#server-form').elements[name].addEventListener('change', () => {
    document.querySelector('#server-form').elements.installConfirmed.checked = false;
    updateVpnOptions();
    updateProvisionButton();
  });
}
document.querySelector('#server-form').elements.host.addEventListener('input', () => {
  sshFingerprint = null;
  document.querySelector('#ssh-probe-result').textContent = '';
  document.querySelector('#fingerprint-confirm-wrap').hidden = true;
  document.querySelector('#server-form').elements.fingerprintConfirmed.checked = false;
  updateProvisionButton();
});
document.querySelector('#server-form').elements.sshPort.addEventListener('input', () => {
  sshFingerprint = null;
  document.querySelector('#ssh-probe-result').textContent = '';
  document.querySelector('#fingerprint-confirm-wrap').hidden = true;
  document.querySelector('#server-form').elements.fingerprintConfirmed.checked = false;
  updateProvisionButton();
});
document.querySelector('#server-form').elements.fingerprintConfirmed.addEventListener('change', updateProvisionButton);
document.querySelector('#server-form').elements.installConfirmed.addEventListener('change', updateProvisionButton);
document.querySelector('#probe-ssh').addEventListener('click', async () => {
  const formElement = document.querySelector('#server-form');
  const host = String(formElement.elements.host.value).trim();
  const sshPort = Number(formElement.elements.sshPort.value) || 22;
  const result = document.querySelector('#ssh-probe-result');
  const button = document.querySelector('#probe-ssh');
  sshFingerprint = null;
  formElement.elements.fingerprintConfirmed.checked = false;
  document.querySelector('#fingerprint-confirm-wrap').hidden = true;
  updateProvisionButton();
  button.disabled = true;
  result.textContent = 'Проверяем SSH и считываем открытый отпечаток… пароль пока не отправляется.';
  try {
    const data = await apiRequest('/admin/servers/ssh-probe', { method: 'POST', body: { host, sshPort } });
    if (host !== String(formElement.elements.host.value).trim() || sshPort !== (Number(formElement.elements.sshPort.value) || 22)) return;
    sshFingerprint = data.fingerprint;
    result.textContent = `Отпечаток SSH: ${data.fingerprint}. Сверьте его с консолью VPS-провайдера перед продолжением.`;
    document.querySelector('#fingerprint-confirm-wrap').hidden = false;
  } catch (error) {
    result.textContent = error.message || 'Не удалось проверить SSH.';
  } finally {
    button.disabled = false;
    updateProvisionButton();
  }
});
document.querySelector('#server-dialog').addEventListener('close', () => {
  const formElement = document.querySelector('#server-form');
  formElement.elements.password.value = '';
  sshFingerprint = null;
  document.querySelector('#ssh-probe-result').textContent = '';
});
document.querySelector('#server-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const formElement = event.currentTarget;
  const form = new FormData(formElement);
  if (liveMode) {
    if (!sshFingerprint || !form.get('fingerprintConfirmed') || !form.get('installConfirmed')) {
      showToast('Сначала проверьте SSH, сверьте отпечаток и подтвердите установку.');
      return;
    }
    if (installingVpn) return;
    const payload = {
      installMode: form.get('installMode'),
      portMode: form.get('portMode'),
      awgPort: Number(form.get('awgPort')) || 5858,
      name: String(form.get('name')).trim() || 'НЕОСЬ · '+String(form.get('host')).trim(),
      country: String(form.get('country')).trim() || 'Не указана',
      code: String(form.get('code')).trim().toUpperCase() || 'XX',
      host: String(form.get('host')).trim(),
      sshPort: Number(form.get('sshPort')) || 22,
      wgPort: Number(form.get('wgPort')) || 28761,
      username: String(form.get('username')).trim(),
      password: String(form.get('password') || ''),
      fingerprint: sshFingerprint,
    };
    form.delete('password');
    installingVpn = true;
    document.querySelector('#save-server').disabled = true;
    document.querySelector('#add-server').disabled = true;
    const locked = [...formElement.elements].filter(el => !el.disabled && el.id !== 'close-server-dialog' && el.id !== 'cancel-server');
    locked.forEach(el => { el.disabled = true; });
    const note = document.querySelector('#server-dialog-note');
    note.textContent = 'Устанавливаем VPN и проверяем запуск. Это может занять несколько минут. Закрытие окна не остановит установку.';
    formElement.elements.password.value = '';
    try {
      const installed = await apiRequest('/admin/servers/provision', { method: 'POST', body: payload });
      const opened = [installed.wg_port, installed.awg_port].filter(Boolean).join(', ');
      const refreshed = await loadLiveData().then(() => true, () => false);
      clearServerDraft();
      document.querySelector('#server-dialog').close();
      formElement.reset();
      showToast('VPN запущен. Разрешите у провайдера UDP ' + opened + '.' + (refreshed ? '' : ' Обновите список серверов.'));
    } catch (error) {
      note.textContent = error.message || 'Не удалось настроить VPS.';
      showToast(note.textContent);
    } finally {
      locked.forEach(el => { el.disabled = false; });
      installingVpn = false;
      document.querySelector('#add-server').disabled = false;
      payload.password = '';
      formElement.elements.password.value = '';
      updateProvisionButton();
    }
    return;
  }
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
  state.activity.unshift({ icon: '⌖', text: `Узел ${server.name} добавлен локально`, time: 'СЕЙЧАС' });
  clearServerDraft();
  save();
  showToast('Демонстрационный узел добавлен в браузер.');
  formElement.reset();
  document.querySelector('#server-dialog').close();
});

document.querySelector('#logout-button').addEventListener('click', async () => {
  try { await apiRequest('/admin/logout', { method: 'POST' }); } catch (_) { /* Clear the local token if the API is offline. */ }
  returnToPreview();
  showToast('Сеанс оператора завершён.');
});

document.querySelector('#servers-table').addEventListener('click', async (event) => {
  const clickTarget = event.target instanceof Element ? event.target : event.target?.parentElement;
  const devicesButton = clickTarget?.closest('.manage-devices');
  if (devicesButton) {
    activeDeviceServer = state.servers.find((item) => String(item.id) === String(devicesButton.dataset.id)) || null;
    if (!activeDeviceServer) {
      showToast('Сервер не найден в данных панели. Обновите список серверов.');
      return;
    }
    document.querySelector('#device-server-title').textContent = `Устройства · ${activeDeviceServer.name}`;
    document.querySelector('#device-form').reset();
    updateDeviceTypeCopy();
    document.querySelector('#peer-status-form').reset();
  issuePassword(document.querySelector('#peer-status-form'),activeDeviceServer);
    document.querySelector('#device-manager-view').hidden = false;
    document.querySelector('#device-profile-view').hidden = true;
    const deviceDialog = document.querySelector('#device-manager-dialog');
    if (!deviceDialog || typeof deviceDialog.showModal !== 'function') {
      showToast('Файлы панели не совпадают по версии. Обновите index.html и app.js вместе.');
      return;
    }
    if (!deviceDialog.open) deviceDialog.showModal();
    try { await refreshDeviceList(); } catch (error) { showToast(error.message || 'Не удалось загрузить устройства.'); }
    return;
  }
  const editButton = event.target.closest('.edit-server');
  if (editButton) {
    const server = state.servers.find((item) => item.id === editButton.dataset.id);
    if (!server) return;
    editingServerId = server.id;
    const formElement = document.querySelector('#edit-server-form');
    formElement.elements.name.value = server.name || '';
    formElement.elements.country.value = server.country || '';
    formElement.elements.code.value = server.code || '';
    formElement.elements.endpoint.value = server.endpoint || '';
    formElement.elements.status.value = server.status || 'offline';
    formElement.elements.load.value = Number(server.load) || 0;
    formElement.elements.ping.value = server.ping == null ? '' : server.ping;
    ['endpoint', 'status', 'load', 'ping'].forEach((field) => { formElement.elements[field].disabled = false; });
    document.querySelector('#edit-server-note').textContent = liveMode && server.provisioned_at
      ? 'Здесь редактируются данные реестра. Изменение адреса, статуса, загрузки или пинга не перенастраивает уже установленный WireGuard на VPS.'
      : 'Можно изменить все поля этой записи. Изменения сохранятся в реестре серверов.';
    document.querySelector('#edit-server-dialog').showModal();
    return;
  }
  const button = event.target.closest('.remove-server');
  if (!button) return;
  if (liveMode) {
    try {
      const node=state.servers.find(s=>s.id===button.dataset.id);
      if(!node)return;
      const target=node.ssh_host||node.endpoint;
      const value=prompt(`Полностью удалить ${node.name} из панели? Все профили этого узла будут удалены для всех устройств. Настройки на самом VPS останутся. Для подтверждения введите ${target}`);
      if(value===null)return;
      if(value.trim()!==target)return showToast('Адрес не совпадает. Сервер сохранён.');
      const result=await apiRequest('/admin/servers/'+encodeURIComponent(node.id)+'/retire',{method:'POST',body:{action:'retire',confirm:value.trim()}});
      await loadLiveData();
      showToast(result.keyCleanupRequired?'Узел удалён. Проверьте удаление ключа управления.':`Узел удалён из панели. Удалено профилей: ${result.profiles}.`);
    } catch (error) {
      showToast(error.message || 'Не удалось удалить сервер.');
    }
  } else {
    state.servers = state.servers.filter((server) => server.id !== button.dataset.id);
    save();
    showToast('Локальная демонстрационная запись удалена.');
  }
});

const phoneForm = document.querySelector('#phone-form');
const deviceForm = document.querySelector('#device-form');
const phoneSelect = deviceForm.elements.phoneId;
const phoneMessage = document.querySelector('#phone-message');
const phoneCode = document.querySelector('#phone-code');
const cancelCode = document.querySelector('#cancel-code');
let pendingPhone;
let codeTimer;
function clearPairCode() {
  clearTimeout(codeTimer);
  phoneCode.textContent = '';
  pendingPhone = null;
  cancelCode.hidden = true;
}
async function refreshPhones() {
  try {
    const phones = await apiRequest('/admin/phones');
    const previous = phoneSelect.value;
    phoneSelect.replaceChildren(new Option(phones.length ? 'Выберите устройство' : 'Сначала привяжите устройство', ''));
    for (const phone of phones) {
      const option = new Option(`${phoneLabel(phone)} · ${phone.email}`,phone.id);
      phoneSelect.add(option);
    }
    if (phones.some(p => p.id === pendingPhone)) {
      phoneSelect.value = pendingPhone;
      clearPairCode();
      document.querySelector('#phone-pair').open = false;
      phoneMessage.textContent = 'Устройство привязано. Укажите название профиля и нажмите «Отправить».';
    } else if (phones.some(p => p.id === previous)) phoneSelect.value = previous;
  } catch (e) { phoneMessage.textContent = e.message; }
}
phoneForm.addEventListener('submit',async event => {
  event.preventDefault();
  const button = phoneForm.querySelector('button[type=submit]');
  button.disabled = true;
  try {
    const result = await apiRequest('/admin/phones',{method:'POST',body:Object.fromEntries(new FormData(phoneForm))});
    clearPairCode();
    pendingPhone = result.id;
    phoneCode.textContent = result.code.match(/.{4}/g).join(' ');
    cancelCode.hidden = false;
    codeTimer = setTimeout(clearPairCode,600000);
    deviceForm.elements.deviceType.value='iphone';
    updateDeviceTypeCopy();
  } catch (e) { phoneMessage.textContent=e.message; }
  finally {button.disabled=false;}
});
document.querySelector('#phone-refresh').onclick = refreshPhones;
cancelCode.onclick = async () => {
  try {
    await apiRequest('/admin/phones/'+encodeURIComponent(pendingPhone),{method:'DELETE'});
    clearPairCode();
    await refreshPhones();
  } catch (e) {phoneMessage.textContent=e.message;}
};
document.querySelector('#phone-remove').onclick = async () => {
  if (!phoneSelect.value || !confirm('Отвязать '+phoneSelect.selectedOptions[0].text+'?')) return;
  try {
    await apiRequest('/admin/phones/'+encodeURIComponent(phoneSelect.value),{method:'DELETE'});
    phoneMessage.textContent='Устройство отвязано.';
    await refreshPhones();
  } catch (e) {phoneMessage.textContent=e.message;}
};
function updateDeviceTypeCopy() {
  const form = document.querySelector('#device-form');
  const isRouter = form.elements.deviceType.value === 'router';
  issuePassword(form,activeDeviceServer);
  const air = ['iphone','awg-iphone'].includes(form.elements.deviceType.value);
  document.querySelector('#phone-target').hidden = !air;
  phoneSelect.disabled = !air;
  form.elements.ownerName.closest('.form-row').hidden = air;
  form.elements.ownerName.disabled = form.elements.ownerEmail.disabled = air;
  form.elements.ownerName.required = form.elements.ownerEmail.required = !air && form.elements.deviceType.value !== 'mobile';
  form.querySelector('[type=submit]').textContent = air ? 'Отправить' : 'Создать профиль';
  phoneMessage.textContent = '';
  const subnetField = form.querySelector('.router-lan-subnet-field');
  subnetField.hidden = !isRouter;
  subnetField.querySelector('input').required = isRouter;
  subnetField.querySelector('input').disabled = !isRouter;
  if (air) {
    document.querySelector('#device-type-note').textContent = form.elements.deviceType.value === 'awg-iphone'
      ? 'Отдельный профиль AmneziaWG 3.1. На ПК нажмите «Обновить», на телефоне обновите профили VPN. Сканировать QR не нужно.'
      : 'Профиль WireGuard появится при открытии НЕОСЬ. Закрытый ключ остаётся на устройстве.';
    refreshPhones();
    return;
  }
  if (form.elements.deviceType.value.startsWith('awg-')) {
    document.querySelector('#device-type-note').textContent = form.elements.deviceType.value === 'awg-router'
      ? 'Отдельный профиль .conf для KeeneticOS 5.2. На VPS нужен работающий AmneziaWG 3.1. Локальную подсеть указывать не нужно.'
      : 'Панель выдаст личный QR-код для AmneziaVPN и файл .conf. На VPS нужен работающий AmneziaWG 3.1.';
    return;
  }
  document.querySelector('#device-type-note').textContent = isRouter
    ? 'Укажите локальную подсеть Keenetic в формате 192.168.1.0/24. VPS добавит её в AllowedIPs и настроит обратный маршрут. Профиль роутера будет создан с MTU 1280 и полным IPv4-маршрутом через туннель. После создания скачайте .conf и импортируйте его в Keenetic: «Другие подключения» → «WireGuard» → «Импорт из файла». IPv6 через этот VPS не идёт. Приватный ключ показывается один раз.'
    : 'Для НЕОСЬ оставьте оба поля владельца пустыми. Приложение запросит почту при сканировании QR. Для других приложений заполните имя и почту сейчас.';
}

document.querySelector('#device-form').elements.deviceType.addEventListener('change', updateDeviceTypeCopy);
updateDeviceTypeCopy();

async function refreshDeviceList() {
  if (!liveMode || !activeDeviceServer) return;
  const peers = await apiRequest(`/admin/servers/${encodeURIComponent(activeDeviceServer.id)}/peers`);
  listedPeers = peers;
  const list = document.querySelector('#device-list');
  const stateLabel = { recent: 'НЕДАВНЕЕ ПОДКЛЮЧЕНИЕ', previous: 'ПОДКЛЮЧАЛОСЬ РАНЬШЕ', never: 'ЕЩЁ НЕ ПОДКЛЮЧАЛОСЬ', unknown: 'СТАТУС НЕИЗВЕСТЕН', revoked: 'ДОСТУП ОТОЗВАН' };
  list.innerHTML = peers.length ? peers.map((peer) => {
    const ownerLine = peer.user_email
      ? `${peer.user_name || 'Пользователь'} · ${peer.user_email}${peer.qr_scan?.scanned_at ? ' · QR активирован в НЕОСЬ' : ''}`
      : peer.qr_scan ? 'Ожидает сканирования в НЕОСЬ' : 'Владелец не указан';
    const handshakeTime = peer.last_handshake_at ? ` · ${new Date(peer.last_handshake_at).toLocaleString('ru-RU')}` : '';
    const ownerAction = peer.status === 'active' && !peer.user_email
      ? `<button class="text-action assign-peer-owner" type="button" data-id="${escapeHtml(peer.id)}">Назначить владельца</button>`
      : '';
    const queued = peer.status === 'active' && peer.delivery?.queued;
    const revokeAction = queued ? '<span class="device-revoked">ОЖИДАЕТ ОТЗЫВА</span>' : peer.status === 'active' || (peer.protocol === 'awg' && peer.status === 'pending')
      ? `<button class="text-action revoke-device" type="button" data-id="${escapeHtml(peer.id)}">Отозвать</button>`
      : '<span class="device-revoked">ОТОЗВАНО</span>';
    const profileKind = peer.source === 'iphone' ? (peer.protocol === 'awg' ? 'НЕОСЬ · AWG · ' : 'НЕОСЬ · WG · ') + escapeHtml(peer.delivery?.label || 'НЕОСЬ') + (peer.status === 'active' ? (queued ? ' · снят с выдачи' : peer.delivery?.received ? ' · получен' : ' · ожидает получения') : '') : peer.protocol === 'awg' ? (peer.device_type === 'router' ? 'Keenetic · AmneziaWG' : 'QR · AmneziaWG') : peer.device_type === 'router' ? 'Keenetic · WireGuard' : peer.source === 'qr' ? 'QR-профиль' : 'профиль';
    return `<div class="device-row"><div><strong>${escapeHtml(peer.name)}</strong><small>${escapeHtml(peer.address)} · ${profileKind} · ${peer.status === 'active' ? 'активен' : peer.status === 'pending' ? 'создание не завершено' : 'отозван'}</small><small class="peer-owner">${escapeHtml(ownerLine)}</small><small class="peer-connection ${peer.connection_state === 'recent' ? 'is-connected' : ''}">${escapeHtml(stateLabel[peer.connection_state] || stateLabel.unknown)}${escapeHtml(handshakeTime)}</small></div><div class="device-row-actions">${ownerAction}${revokeAction}</div></div>`;
  }).join('') : '<div class="device-empty">Профилей пока нет. Создайте первое устройство выше.</div>';
}

document.querySelector('#device-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  if (!activeDeviceServer) return;
  const form = event.currentTarget;
  const submit = form.querySelector('[type="submit"]');
  const body = {
    name: form.elements.name.value.trim(),
    deviceType: form.elements.deviceType.value,
    phoneId: phoneSelect.value,
    routerLanSubnet: form.elements.routerLanSubnet.value.trim(),
    ownerName: form.elements.ownerName.value.trim(),
    ownerEmail: form.elements.ownerEmail.value.trim(),
    password: form.elements.password.disabled?undefined:form.elements.password.value,
  };
  if (body.deviceType === 'mobile' && Boolean(body.ownerName) !== Boolean(body.ownerEmail)) {
    body.password = '';
    showToast('Заполните и имя, и почту владельца или оставьте оба поля пустыми.');
    return;
  }
  submit.disabled = true;
  try {
    const result = await apiRequest(`/admin/servers/${encodeURIComponent(activeDeviceServer.id)}/peers`, { method: 'POST', body });
    if (result.peer.source === 'iphone') {
      phoneMessage.textContent = 'Ожидает получения. Откройте «Профили» в НЕОСЬ и обновите список. Затем нажмите «Обновить» в панели.';
      form.elements.name.value = '';
      refreshDeviceList().catch(() => {});
      loadLiveData().catch(() => {});
      return;
    }
    const isRouter = result.peer.deviceType === 'router';
    generatedProfile = { name: result.peer.name, config: result.config };
    document.querySelector('#profile-device-title').textContent = result.peer.name;
    const profileQr = document.querySelector('#profile-qr');
    profileQr.hidden = isRouter;
    profileQr.style.display = isRouter ? 'none' : 'block';
    if (isRouter) profileQr.removeAttribute('src');
    else profileQr.src = result.qrDataUrl;
    document.querySelector('#profile-instructions').textContent = result.peer.protocol === 'awg'
      ? (isRouter ? 'Скачайте файл .conf и импортируйте в Keenetic через «Интернет → Другие подключения → Загрузить из файла». Сохраните файл сейчас.'
        : 'Откройте AmneziaVPN → «+» → сканирование QR-кода. Сохраните профиль сейчас. Он предназначен для одного устройства.')
      : isRouter
      ? `Профиль Keenetic готов для подсети ${result.peer.routerLanSubnet}. В нём задан MTU 1280 и весь IPv4-трафик направляется в туннель. Скачайте .conf и импортируйте его в Keenetic: «Другие подключения» → «WireGuard» → «Импорт из файла», затем включите соединение. Серверный пир и обратный маршрут для этой подсети уже добавлены на VPS; IPv6 через этот VPS не идёт.`
      : 'Откройте «Профили» в НЕОСЬ и отсканируйте QR. Если телефон ещё не привязан, введите почту. Соблюдайте конфиденциальность кода и файла. Внешние приложения не сообщают об активации.';
    document.querySelector('#download-profile').textContent = isRouter ? 'Скачать .conf для Keenetic' : 'Скачать .conf';
    document.querySelector('#profile-config').value = result.config;
    document.querySelector('#device-manager-view').hidden = true;
    document.querySelector('#device-profile-view').hidden = false;
    loadLiveData().catch(() => {});
  } catch (error) {
    phoneMessage.textContent = error.message || 'Не удалось создать профиль устройства.';
  } finally {
    form.elements.password.value = '';
    submit.disabled = false;
  }
});

document.querySelector('#refresh-devices').addEventListener('click', async () => {
  try { await refreshDeviceList(); } catch (error) { showToast(error.message || 'Не удалось обновить список устройств.'); }
});

document.querySelector('#peer-status-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  if (!activeDeviceServer) return;
  const form = event.currentTarget;
  const button = form.querySelector('[type="submit"]');
  const body = form.elements.password.disabled ? {} : { password: form.elements.password.value };
  button.disabled = true;
  try {
    const peers = await apiRequest(`/admin/servers/${encodeURIComponent(activeDeviceServer.id)}/peers/status`, { method: 'POST', body });
    listedPeers = peers;
    await refreshDeviceList();
    await loadLiveData();
    showToast('Статусы VPN обновлены.');
  } catch (error) {
    showToast(error.message || 'Не удалось проверить подключения.');
  } finally {
    form.elements.password.value = '';
    button.disabled = false;
  }
});

document.querySelector('#device-list').addEventListener('click', (event) => {
  const assignButton = event.target.closest('.assign-peer-owner');
  if (assignButton && activeDeviceServer) {
    assigningPeerOwner = { id: assignButton.dataset.id, serverId: activeDeviceServer.id };
    const peer = listedPeers.find((item) => item.id === assigningPeerOwner.id);
    document.querySelector('#assign-peer-owner-note').textContent = `Устройство «${peer?.name || 'без названия'}». Укажите владельца, которому выдали этот QR-профиль.`;
    document.querySelector('#assign-peer-owner-form').reset();
    document.querySelector('#assign-peer-owner-dialog').showModal();
    return;
  }
  const button = event.target.closest('.revoke-device');
  if (!button || !activeDeviceServer) return;
  const peer = listedPeers.find(p=>p.id===button.dataset.id);
  revokingPeer = { id: button.dataset.id, serverId: activeDeviceServer.id,
    defer: activeDeviceServer.automaticIssue===true && peer?.source==='iphone' && !!peer.delivery && peer.status==='active' };
  const row = button.closest('.device-row');
  document.querySelector('#revoke-device-name').textContent = `Устройство «${row?.querySelector('strong')?.textContent || 'без названия'}» будет отключено.`;
  if (revokingPeer.defer) document.querySelector('#revoke-device-name').textContent += ' Профиль исчезнет из выдачи сразу. Если узел недоступен, панель автоматически повторит отзыв после его включения.';
  document.querySelector('#revoke-device-form').reset();
  issuePassword(document.querySelector('#revoke-device-form'),activeDeviceServer);
  document.querySelector('#revoke-device-dialog').showModal();
});

document.querySelector('#assign-peer-owner-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  if (!assigningPeerOwner) return;
  const form = event.currentTarget;
  const button = form.querySelector('[type="submit"]');
  button.disabled = true;
  try {
    await apiRequest(`/admin/servers/${encodeURIComponent(assigningPeerOwner.serverId)}/peers/${encodeURIComponent(assigningPeerOwner.id)}/owner`, {
      method: 'PATCH',
      body: { ownerName: form.elements.ownerName.value.trim(), ownerEmail: form.elements.ownerEmail.value.trim(), onlyUnassigned: true },
    });
    document.querySelector('#assign-peer-owner-dialog').close();
    await refreshDeviceList();
    await loadLiveData();
    showToast('QR-профиль связан с пользователем.');
  } catch (error) {
    showToast(error.message || 'Не удалось назначить владельца.');
  } finally {
    button.disabled = false;
  }
});

document.querySelector('#revoke-device-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  if (!revokingPeer) return;
  const form = event.currentTarget;
  const button = form.querySelector('[type="submit"]');
  const body = form.elements.password.disabled ? {} : { password: form.elements.password.value };
  button.disabled = true;
  try {
    const result = revokingPeer.defer
      ? await apiRequest('/admin/phones/revocations/'+encodeURIComponent(revokingPeer.id),{method:'POST',body:{serverId:revokingPeer.serverId}})
      : await apiRequest(`/admin/servers/${encodeURIComponent(revokingPeer.serverId)}/peers/${encodeURIComponent(revokingPeer.id)}`, { method: 'DELETE', body });
    document.querySelector('#revoke-device-dialog').close();
    await refreshDeviceList();
    await loadLiveData();
    showToast(result?.queued ? 'Профиль снят с выдачи. Ожидается подтверждение от сервера.' : 'Доступ устройства отозван.');
  } catch (error) {
    showToast(error.message || 'Не удалось отозвать устройство.');
  } finally {
    form.elements.password.value = '';
    button.disabled = false;
  }
});

document.querySelector('#copy-profile').addEventListener('click', async () => {
  if (!generatedProfile) return;
  try {
    await navigator.clipboard.writeText(generatedProfile.config);
    showToast('Конфигурация скопирована. Сохраните её в безопасном месте.');
  } catch (_) {
    showToast('Браузер запретил копирование. Скачайте файл .conf.');
  }
});

document.querySelector('#download-profile').addEventListener('click', () => {
  if (!generatedProfile) return;
  const blob = new Blob([generatedProfile.config], { type: 'text/plain;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = `${generatedProfile.name.replace(/[^\p{L}\p{N}._-]+/gu, '_')}.conf`;
  link.click();
  URL.revokeObjectURL(url);
  showToast('Профиль скачан. Храните файл как пароль.');
});

function closeDeviceManager() {
  const dialog = document.querySelector('#device-manager-dialog');
  if (dialog.open) dialog.close();
}

document.querySelector('#close-device-manager').addEventListener('click', closeDeviceManager);
document.querySelector('#close-profile-view').addEventListener('click', closeDeviceManager);
document.querySelector('#device-manager-dialog').addEventListener('close', () => {
  clearPairCode();
  phoneForm.reset();
  document.querySelector('#phone-pair').open = false;
  phoneSelect.replaceChildren(new Option('Выберите устройство',''));
  generatedProfile = null;
  document.querySelector('#profile-qr').removeAttribute('src');
  document.querySelector('#profile-qr').hidden = false;
  document.querySelector('#profile-qr').style.display = '';
  document.querySelector('#profile-instructions').textContent = 'Секретный ключ показан один раз. Отсканируйте QR-код WireGuard на телефоне или скачайте файл конфигурации и сохраните его в безопасном месте.';
  document.querySelector('#download-profile').textContent = 'Скачать .conf';
  document.querySelector('#profile-config').value = '';
  document.querySelector('#device-form').reset();
  updateDeviceTypeCopy();
  document.querySelector('#peer-status-form').reset();
  listedPeers = [];
  activeDeviceServer = null;
});

document.querySelector('#close-revoke-device').addEventListener('click', () => document.querySelector('#revoke-device-dialog').close());
document.querySelector('#cancel-revoke-device').addEventListener('click', () => document.querySelector('#revoke-device-dialog').close());
document.querySelector('#revoke-device-dialog').addEventListener('close', () => {
  revokingPeer = null;
  document.querySelector('#revoke-device-form').reset();
});

document.querySelector('#close-assign-peer-owner').addEventListener('click', () => document.querySelector('#assign-peer-owner-dialog').close());
document.querySelector('#cancel-assign-peer-owner').addEventListener('click', () => document.querySelector('#assign-peer-owner-dialog').close());
document.querySelector('#assign-peer-owner-dialog').addEventListener('close', () => {
  assigningPeerOwner = null;
  document.querySelector('#assign-peer-owner-form').reset();
});

document.querySelector('#edit-server-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const formElement = event.currentTarget;
  const server = state.servers.find((item) => item.id === editingServerId);
  if (!server) {
    document.querySelector('#edit-server-dialog').close();
    return;
  }
  const patch = {
    name: formElement.elements.name.value.trim(),
    country: formElement.elements.country.value.trim(),
    code: formElement.elements.code.value.trim().toUpperCase(),
  };
  if (!(liveMode && server.provisioned_at)) {
    patch.endpoint = formElement.elements.endpoint.value.trim();
    patch.status = formElement.elements.status.value;
    patch.load = Number(formElement.elements.load.value);
    patch.ping = formElement.elements.ping.value === '' ? null : Number(formElement.elements.ping.value);
  }
  const button = formElement.querySelector('[type="submit"]');
  button.disabled = true;
  try {
    if (liveMode) {
      await apiRequest(`/admin/servers/${encodeURIComponent(server.id)}`, { method: 'PATCH', body: patch });
      await loadLiveData();
    } else {
      state.servers = state.servers.map((item) => item.id === server.id ? { ...item, ...patch } : item);
      state.activity.unshift({ icon: '✎', text: `Узел ${patch.name} обновлён локально`, time: 'СЕЙЧАС' });
      save();
    }
    document.querySelector('#edit-server-dialog').close();
    showToast(liveMode ? 'Изменения сервера сохранены.' : 'Изменения сохранены в браузере.');
  } catch (error) {
    showToast(error.message || 'Не удалось сохранить изменения сервера.');
  } finally {
    button.disabled = false;
  }
});

document.querySelector('#close-edit-server').addEventListener('click', () => document.querySelector('#edit-server-dialog').close());
document.querySelector('#cancel-edit-server').addEventListener('click', () => document.querySelector('#edit-server-dialog').close());
document.querySelector('#edit-server-dialog').addEventListener('close', () => { editingServerId = null; });

document.querySelector('#dismiss-banner').addEventListener('click', () => {
  document.querySelector('.demo-banner').remove();
  sessionStorage.setItem('neos.banner.dismissed', '1');
});
if (sessionStorage.getItem('neos.banner.dismissed') === '1') document.querySelector('.demo-banner').remove();

document.querySelector('#refresh-button').addEventListener('click', async () => {
  if (liveMode) {
    try {
      await loadLiveData();
      showToast('Данные обновлены с API.');
    } catch (error) {
      showToast(error.message || 'Не удалось обновить данные.');
    }
  } else {
    state = readData();
    render();
    showToast('Локальный просмотр обновлён.');
  }
});

document.querySelector('#copy-api-contract').addEventListener('click', async () => {
  const endpoints = [
    'GET /api/health', 'POST /api/admin/login', 'GET /api/admin/session',
    'POST /api/admin/logout', 'GET /api/admin/overview',
    'GET|POST|PATCH|DELETE /api/admin/servers', 'GET /api/admin/users',
    'GET|POST /api/admin/servers/:id/peers', 'DELETE /api/admin/servers/:id/peers/:peerId',
    'POST /api/admin/servers/ssh-probe', 'POST /api/admin/servers/provision',
    'GET /api/admin/plans', 'GET /api/admin/subscriptions',
    'GET /api/admin/activity', 'GET /api/admin/wireguard/status',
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
updateEnvironment();
render();
if (apiOrigin && location.protocol !== 'file:' && apiOrigin === location.origin) {
  document.querySelector('#admin-login-dialog').showModal();
}

function personControls(user) {
  if(!liveMode)return '';
  const active=user.profiles?.some(p=>p.status==='active');
  return '<div class="person-actions">'+[
    ['revoke','Отозвать','M5 5l14 14 M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0'],
    ['delete','Удалить','M3 6h18 M9 6V3h6v3 M6 6l1 15h10l1-15 M10 10v7 M14 10v7'],
    ['check','Проверить соединение','M2 12h5l3-8 4 16 3-8h5']
  ].map(([op,title,path])=>'<button type="button" class="person-action" data-op="'+op+'" '+(op==='check'?'aria-expanded="'+inlineChecks.has(user.id)+'"':'')+' data-person="'+escapeHtml(user.id)+'" title="'+title+'" aria-label="'+title+' · '+escapeHtml(user.name)+'" '+(op==='revoke'&&!active?'disabled':'')+'><svg viewBox="0 0 24 24" aria-hidden="true"><path d="'+path+'"/></svg><span>'+title+'</span></button>').join('')+'</div><div class="inline-stats" aria-live="polite">'+inlineStats(user.id)+'</div>';
}
function currentRates(rows,previous){
  let down=0,up=0;
  if(!rows.length)return null;
  for(const row of rows){
    const a=previous.get(row.id),b=row.sample;
    if(!a||!b||b.at<=a.at||b.sent<a.sent||b.received<a.received)return null;
    down+=(b.sent-a.sent)*8000/(b.at-a.at);
    up+=(b.received-a.received)*8000/(b.at-a.at);
  }
  return [down,up];
}
function rateText(bits){
  const level=bits>=1e9?3:bits>=1e6?2:bits>=1000?1:0;
  return '<b>'+Number((bits/1000**level).toFixed(2)).toLocaleString('ru-RU')+'</b>'+['бит/с','Кбит/с','Мбит/с','Гбит/с'][level];
}
const personDialog=document.querySelector('#person-dialog');
let personRun=0;
let personBusy=false;
personDialog.addEventListener('cancel',e=>{if(personBusy)e.preventDefault()});
personDialog.addEventListener('close',()=>{personRun++;refreshPeople()});
function inlineStats(id){
  const view=inlineChecks.get(id);
  if(!view)return '';
  const meters=['Статус','↓ Приём','↑ Отдача'].map((title,i)=>{
    const value=i===0?escapeHtml(view.label):view.rates?rateText(view.rates[i-1]):'—';
    return '<div><div class="person-meter '+(!i&&view.online?'is-online':'')+'">'+value+'</div>'+title+'</div>';
  });
  return '<div class="person-meters">'+meters.join('')+'</div><small>'+escapeHtml(view.note)+'</small>';
}
function paintStats(id){
  const btn=Array.from(document.querySelectorAll('#users-table [data-op="check"]')).find(el=>el.dataset.person===id);
  if(!btn)return;
  btn.setAttribute('aria-expanded',String(inlineChecks.has(id)));
  btn.closest('.person-actions').nextElementSibling.innerHTML=inlineStats(id);
}
async function toggleCheck(id,url){
  if(inlineChecks.delete(id)){paintStats(id);return;}
  const view={label:'—',note:'Проверяем соединение…'};
  inlineChecks.set(id,view);
  paintStats(id);
  let previous=new Map();
  while(inlineChecks.get(id)===view){
    if(!personById(id)){inlineChecks.delete(id);return;}
    if(!document.hidden&&document.querySelector('#page-users').classList.contains('active')){
      try{
        const data=await apiRequest(url+'/connection');
        if(inlineChecks.get(id)!==view)return;
        const rows=data.profiles;
        view.online=rows.some(p=>p.state==='recent');
        const unknown=rows.some(p=>p.state==='unknown'||!p.sample);
        view.rates=currentRates(rows,previous);
        previous=new Map(rows.map(p=>[p.id,p.sample]));
        view.label=view.online?'В сети':unknown?'Нет данных':rows.length?'Не в сети':'Нет профиля';
        view.note=!rows.length?'Нет активных профилей':unknown?'Данные неполные':view.rates?
          'Обновлено в '+new Date(data.checkedAt).toLocaleTimeString('ru-RU'):'Замер скорости · 8 сек.';
      }catch(error){
        if(inlineChecks.get(id)!==view)return;
        previous.clear();
        Object.assign(view,{label:'Нет данных',online:false,rates:null,note:error.message});
      }
      paintStats(id);
    }else previous.clear();
    await new Promise(resolve=>setTimeout(resolve,8000));
  }
}
document.querySelector('#users-table').addEventListener('click',event=>{
  const button=event.target.closest('button[data-person]');
  if(!button||!liveMode||personBusy)return;
  const user=personById(button.dataset.person);
  if(!user)return;
  const op=button.dataset.op;
  const url=user.ownerId?'/admin/users/'+encodeURIComponent(user.ownerId)+'/profiles/'+encodeURIComponent(user.peerId):user.peerId?'/admin/unassigned/'+encodeURIComponent(user.peerId):'/admin/users/'+encodeURIComponent(user.id);
  if(op==='check'){toggleCheck(user.id,url);return;}
  const deleting=op==='delete';
  const profiles=user.profiles.filter(p=>p.status==='active').map(p=>p.id);
  const note=personDialog.querySelector('p'),ok=personDialog.querySelector('.person-ok'),back=personDialog.querySelector('.person-back');
  personDialog.querySelector('h2').textContent=deleting?(user.peerId?'Удалить профиль?':'Удалить пользователя?'):'Отозвать доступ?';
  personDialog.querySelector('strong').textContent=user.name+' · '+user.email;
  ok.hidden=false;
  ok.textContent=deleting?'Удалить полностью':'Отозвать';
  back.textContent='Отмена';
  back.onclick=()=>personDialog.close();
  note.textContent='Активных профилей — '+profiles.length+'. '+(deleting?
    'Доступ будет отозван. Учётная запись, все профили, подписки, сеансы и привязки устройств будут удалены без возможности отмены.':
    'Все действующие VPN-профили перестанут работать. Учётная запись и привязки устройств сохранятся.');
  if(user.peerId)note.textContent=deleting?'Этот профиль и его QR-код будут удалены. Активный доступ будет отозван. Отменить удаление нельзя.':'Профиль перестанет работать, запись сохранится.';
  if(user.ownerId)note.textContent+=' Владелец и остальные профили сохранятся.';
  personDialog.showModal();
  const run=++personRun;
  ok.onclick=async()=>{
    if(personBusy||run!==personRun)return;
    personBusy=back.disabled=ok.disabled=true;
    note.textContent='Ждём подтверждения от серверов…';
    try{
      await apiRequest(url+(deleting?'':'/revoke'),{method:deleting?'DELETE':'POST',body:{confirm:op,profiles}});
      inlineChecks.delete(user.id);paintStats(user.id);
      personDialog.close();
      showToast(deleting?(user.peerId?'Профиль удалён':'Пользователь удалён'):'Доступ отозван');
    }catch(error){note.textContent=error.message;ok.hidden=true;back.textContent='Закрыть';}
    finally{
      personBusy=back.disabled=ok.disabled=false;
      await loadLiveData().catch(()=>showToast('Обновите список пользователей.'));
    }
  };
});

for (const platform of ['android','ios','windows']) {
if(!document.querySelector('#'+platform+'-open'))continue;
const otaDialog=document.querySelector('#'+platform+'-dialog');
const ota=id=>document.querySelector('#'+platform+'-'+id);
let otaInfo=null, otaEnabled=false;
function clearAndroidLink(){
  ota('link').hidden=true;
  ota('file').removeAttribute('href');
  ota('image').removeAttribute('src');
  ota('copy').textContent='Скопировать ссылку';
}
async function loadAndroid(action){
  const session=apiToken;
  if(!session||!liveMode)return;
  clearAndroidLink();
  ota('enable').disabled=ota('qr').disabled=true;
  ota('status').textContent='Проверяем сборку…';
  try {
    const response=await apiRequest('/admin/'+platform,action?{method:'POST',body:{action,sha256:otaInfo.sha256}}:{});
    if(!otaDialog.open||session!==apiToken)return;
    if(!action)otaInfo=response.info;
    if(!otaInfo)throw Error('На сервере нет подготовленной сборки.');
    if(action==='qr'){
      ota('file').href=response.url;
      ota('image').src=response.qr;
      ota('link').hidden=false;
    }else otaEnabled=response.enabled;
    ota('status').textContent='НЕОСЬ '+otaInfo.version+' · Сборка '+otaInfo.build+' · '+Math.ceil(otaInfo.size/1048576)+' МБ · '+(otaEnabled?'Выдача включена':'Выдача выключена');
    if(platform==='windows'&&otaInfo.ru)ota('status').textContent+=' · '+otaInfo.ru;
    ota('enable').textContent=otaEnabled?'Остановить выдачу':'Включить выдачу';
    ota('enable').disabled=false;
    ota('qr').disabled=!otaEnabled;
  }catch(error){ota('status').textContent=error.message;}
}
ota('open').onclick=()=>{otaInfo=null;otaDialog.showModal();loadAndroid();};
ota('close').onclick=()=>otaDialog.close();
otaDialog.onclose=clearAndroidLink;
ota('enable').onclick=()=>loadAndroid(otaEnabled?'disable':'enable');
ota('qr').onclick=()=>loadAndroid('qr');
ota('copy').onclick=async()=>{
  try{await navigator.clipboard.writeText(ota('file').href);ota('copy').textContent='Скопировано';}
  catch{ota('status').textContent='Скопируйте адрес ссылки «Скачать файл».';}
};

}
