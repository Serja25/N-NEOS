import crypto from 'node:crypto';
import fs from 'node:fs';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import Database from 'better-sqlite3';
import express from 'express';
import { Client } from 'ssh2';

const here = path.dirname(fileURLToPath(import.meta.url));
const dataDirectory = path.dirname(process.env.NEOS_DB_PATH || path.join(here, 'data', 'neos.sqlite'));
fs.mkdirSync(dataDirectory, { recursive: true, mode: 0o700 });
const databasePath = process.env.NEOS_DB_PATH || path.join(dataDirectory, 'neos.sqlite');
const db = new Database(databasePath);
db.pragma('journal_mode = WAL');
db.pragma('foreign_keys = ON');
db.exec(`
  CREATE TABLE IF NOT EXISTS admins (
    id TEXT PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    password_salt TEXT NOT NULL,
    password_hash TEXT NOT NULL,
    created_at TEXT NOT NULL
  );
  CREATE TABLE IF NOT EXISTS sessions (
    token_hash TEXT PRIMARY KEY,
    admin_id TEXT NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
    expires_at INTEGER NOT NULL,
    created_at TEXT NOT NULL
  );
  CREATE TABLE IF NOT EXISTS servers (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    country TEXT NOT NULL,
    code TEXT NOT NULL,
    endpoint TEXT NOT NULL,
    status TEXT NOT NULL CHECK(status IN ('online', 'offline', 'maintenance')),
    load INTEGER NOT NULL DEFAULT 0 CHECK(load BETWEEN 0 AND 100),
    ping INTEGER CHECK(ping IS NULL OR ping >= 0),
    ssh_host TEXT,
    ssh_port INTEGER,
    ssh_user TEXT,
    ssh_fingerprint TEXT,
    wg_interface TEXT,
    wg_public_key TEXT,
    wg_port INTEGER,
    provisioned_at TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
  );
  CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    plan TEXT NOT NULL DEFAULT '—',
    devices INTEGER NOT NULL DEFAULT 0 CHECK(devices >= 0),
    state TEXT NOT NULL CHECK(state IN ('active', 'pending', 'disabled')),
    created_at TEXT NOT NULL
  );
  CREATE TABLE IF NOT EXISTS plans (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    price TEXT NOT NULL,
    period TEXT NOT NULL,
    description TEXT NOT NULL,
    features_json TEXT NOT NULL,
    featured INTEGER NOT NULL DEFAULT 0 CHECK(featured IN (0, 1)),
    enabled INTEGER NOT NULL DEFAULT 1 CHECK(enabled IN (0, 1)),
    created_at TEXT NOT NULL
  );
  CREATE TABLE IF NOT EXISTS subscriptions (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    plan_id TEXT NOT NULL REFERENCES plans(id),
    status TEXT NOT NULL CHECK(status IN ('active', 'expired', 'cancelled', 'pending')),
    starts_at TEXT NOT NULL,
    expires_at TEXT NOT NULL,
    auto_renew INTEGER NOT NULL DEFAULT 0 CHECK(auto_renew IN (0, 1))
  );
  CREATE TABLE IF NOT EXISTS activity (
    id TEXT PRIMARY KEY,
    kind TEXT NOT NULL,
    details TEXT NOT NULL,
    created_at TEXT NOT NULL
  );
`);

const serverColumns = new Set(db.prepare('PRAGMA table_info(servers)').all().map((column) => column.name));
for (const [column, definition] of Object.entries({
  ssh_host: 'TEXT', ssh_port: 'INTEGER', ssh_user: 'TEXT', ssh_fingerprint: 'TEXT',
  wg_interface: 'TEXT', wg_public_key: 'TEXT', wg_port: 'INTEGER', provisioned_at: 'TEXT',
})) {
  if (!serverColumns.has(column)) db.exec(`ALTER TABLE servers ADD COLUMN ${column} ${definition}`);
}

const nowIso = () => new Date().toISOString();
const id = () => crypto.randomUUID();
const tokenDigest = (token) => crypto.createHash('sha256').update(token).digest('hex');
const passwordHash = (password, salt) => crypto.scryptSync(password, salt, 64, { N: 32768, r: 8, p: 1, maxmem: 64 * 1024 * 1024 }).toString('hex');

function bootstrapAdmin() {
  const existing = db.prepare('SELECT id FROM admins LIMIT 1').get();
  if (existing) return;
  const email = String(process.env.NEOS_ADMIN_EMAIL || '').trim().toLowerCase();
  const password = String(process.env.NEOS_ADMIN_PASSWORD || '');
  if (!email || !/^\S+@\S+\.\S+$/.test(email) || password.length < 16 || password.includes('replace-with-')) {
    throw new Error('Set NEOS_ADMIN_EMAIL and a unique NEOS_ADMIN_PASSWORD of at least 16 characters before first start.');
  }
  const salt = crypto.randomBytes(16).toString('hex');
  db.prepare('INSERT INTO admins(id, email, password_salt, password_hash, created_at) VALUES (?, ?, ?, ?, ?)')
    .run(id(), email, salt, passwordHash(password, salt), nowIso());
  console.log(`Created the initial administrator account for ${email}.`);
}

bootstrapAdmin();
db.prepare('DELETE FROM sessions WHERE expires_at <= ?').run(Date.now());
const sessionCleanup = setInterval(() => db.prepare('DELETE FROM sessions WHERE expires_at <= ?').run(Date.now()), 30 * 60 * 1000);
sessionCleanup.unref();

const app = express();
app.disable('x-powered-by');
// The API is private to the Caddy container, so one trusted proxy hop is expected.
app.set('trust proxy', 1);
app.use((req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Cache-Control', 'no-store');
  next();
});
app.use(express.json({ limit: '32kb', strict: true }));

const failedLogins = new Map();
const operationLimits = new Map();
const loginWindowMs = 15 * 60 * 1000;
const loginMaxAttempts = 6;
const sessionDurationMs = 8 * 60 * 60 * 1000;
const installerPath = path.join(here, 'provision', 'wireguard-install.sh');

function allowOperation(key, limit, windowMs) {
  const now = Date.now();
  if (operationLimits.size > 1000) {
    for (const [storedKey, entry] of operationLimits) {
      if (now - entry.startedAt >= windowMs) operationLimits.delete(storedKey);
    }
  }
  const previous = operationLimits.get(key);
  if (!previous || now - previous.startedAt >= windowMs) {
    operationLimits.set(key, { count: 1, startedAt: now });
    return true;
  }
  if (previous.count >= limit) return false;
  previous.count += 1;
  return true;
}

function publicIpv4(value) {
  if (typeof value !== 'string' || !net.isIPv4(value)) return false;
  const [a, b, c] = value.split('.').map(Number);
  if (a === 0 || a === 10 || a === 127 || a >= 224) return false;
  if (a === 100 && b >= 64 && b <= 127) return false;
  if (a === 169 && b === 254) return false;
  if (a === 172 && b >= 16 && b <= 31) return false;
  if (a === 192 && (b === 168 || (b === 0 && c <= 2) || (b === 88 && c === 99))) return false;
  if (a === 198 && (b === 18 || b === 19 || (b === 51 && c === 100))) return false;
  if (a === 203 && b === 0 && c === 113) return false;
  if (a === 240) return false;
  return true;
}

function parseSshPort(value) {
  const port = Number(value ?? 22);
  if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('Порт SSH должен быть числом от 1 до 65535.');
  return port;
}

function parseWireGuardPort(value) {
  const port = Number(value ?? 51820);
  if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('UDP-порт WireGuard должен быть числом от 1 до 65535.');
  return port;
}

function sshFingerprint(hostKey) {
  const digest = crypto.createHash('sha256').update(hostKey).digest('base64').replace(/=+$/, '');
  return `SHA256:${digest}`;
}

function probeSshHostKey(host, port) {
  return new Promise((resolve, reject) => {
    const client = new Client();
    let fingerprint = null;
    let settled = false;
    const finish = (error) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      client.destroy();
      if (fingerprint) resolve(fingerprint);
      else reject(error || new Error('Не удалось получить SSH-отпечаток.'));
    };
    const timer = setTimeout(() => finish(new Error('Время ожидания SSH истекло. Проверьте IP и порт.')), 12000);
    timer.unref();
    client.on('error', (error) => finish(error));
    client.on('close', () => finish(new Error('SSH-соединение закрыто до получения отпечатка.')));
    try {
      client.connect({
        host, port, username: 'neos-hostkey-probe', readyTimeout: 10000,
        hostVerifier: (hostKey, callback) => {
          fingerprint = sshFingerprint(hostKey);
          callback(false);
        },
      });
    } catch (error) {
      finish(error);
    }
  });
}

function runRemoteCommand(client, command, input = '', timeoutMs = 180000, secret = '') {
  return new Promise((resolve, reject) => {
    client.exec(command, (error, stream) => {
      if (error) return reject(error);
      let stdout = '';
      let stderr = '';
      let settled = false;
      let outputError = null;
      const timer = setTimeout(() => {
        if (settled) return;
        settled = true;
        stream.close();
        reject(new Error('Время ожидания команды на сервере истекло.'));
      }, timeoutMs);
      const append = (current, chunk) => {
        const next = current + chunk.toString('utf8');
        if (next.length > 65536) throw new Error('Ответ сервера превышает допустимый размер.');
        return next;
      };
      stream.on('data', (chunk) => {
        try { stdout = append(stdout, chunk); } catch (streamError) { outputError = streamError; stream.close(); }
      });
      stream.stderr.on('data', (chunk) => {
        try { stderr = append(stderr, chunk); } catch (streamError) { outputError = streamError; stream.close(); }
      });
      stream.on('error', (streamError) => {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        reject(streamError);
      });
      stream.on('close', (code, signal) => {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        if (outputError) return reject(outputError);
        const redact = (value) => secret ? value.split(secret).join('[скрыто]') : value;
        resolve({ code: code ?? 1, signal, stdout: redact(stdout), stderr: redact(stderr) });
      });
      if (input) stream.write(input);
      stream.end();
    });
  });
}

function provisionWireGuard({ host, sshPort, username, password, fingerprint, wgPort }) {
  return new Promise((resolve, reject) => {
    const client = new Client();
    let finished = false;
    const finish = (error, result) => {
      if (finished) return;
      finished = true;
      client.end();
      if (error) reject(error);
      else resolve(result);
    };
    const timeout = setTimeout(() => finish(new Error('SSH-соединение для установки превысило время ожидания.')), 210000);
    timeout.unref();
    client.on('error', (error) => {
      clearTimeout(timeout);
      finish(error);
    });
    client.on('ready', async () => {
      try {
        const identity = await runRemoteCommand(client, 'id -u', '', 10000);
        if (identity.code !== 0 || !/^\s*\d+\s*$/.test(identity.stdout)) throw new Error('Не удалось определить права SSH-пользователя.');
        const isRoot = identity.stdout.trim() === '0';
        const script = fs.readFileSync(installerPath, 'utf8').replace('__WG_PORT__', String(wgPort));
        let command = 'bash -s';
        let input = script;
        if (!isRoot) {
          const passwordlessSudo = await runRemoteCommand(client, 'sudo -n true', '', 10000);
          if (passwordlessSudo.code === 0) {
            command = 'sudo -n bash -s';
          } else {
            command = "sudo -S -p '' bash -s";
            input = `${password}\n${script}`;
          }
        }
        const result = await runRemoteCommand(client, command, input, 180000, password);
        if (result.code !== 0) {
          const detail = (result.stderr || result.stdout).trim().slice(-1800);
          throw new Error(detail ? `Установка WireGuard остановлена: ${detail}` : 'Установка WireGuard завершилась с ошибкой.');
        }
        const marker = result.stdout.split(/\r?\n/).find((line) => line.startsWith('NEOS_RESULT:'));
        if (!marker) throw new Error('Установка завершилась без подтверждения результата.');
        let details;
        try { details = JSON.parse(Buffer.from(marker.slice('NEOS_RESULT:'.length), 'base64').toString('utf8')); }
        catch { throw new Error('Сервер вернул некорректное подтверждение установки.'); }
        if (details.interface !== 'neos0' || !/^[A-Za-z0-9+/]{43}=$/.test(details.publicKey || '')) throw new Error('Не удалось проверить результат установки WireGuard.');
        finish(null, details);
      } catch (error) {
        clearTimeout(timeout);
        finish(error);
      }
    });
    try {
      client.connect({
        host, port: sshPort, username, password, readyTimeout: 15000,
        keepaliveInterval: 10000, keepaliveCountMax: 3,
        hostVerifier: (hostKey, callback) => callback(sshFingerprint(hostKey) === fingerprint),
      });
    } catch (error) {
      clearTimeout(timeout);
      finish(error);
    }
  });
}

function reject(res, status, message) {
  return res.status(status).json({ error: { message } });
}

function cleanText(value, field, max = 120) {
  if (typeof value !== 'string') throw new Error(`${field} must be text.`);
  const result = value.trim();
  if (!result || result.length > max) throw new Error(`${field} is required and must be no longer than ${max} characters.`);
  return result;
}

function parseServerInput(body, partial = false) {
  const output = {};
  const assignText = (key, max) => {
    if (!partial || Object.hasOwn(body, key)) output[key] = cleanText(body[key], key, max);
  };
  assignText('name', 80);
  assignText('country', 60);
  assignText('code', 2);
  assignText('endpoint', 180);
  if (output.code && !/^[a-z]{2}$/i.test(output.code)) throw new Error('code must be a two-letter country code.');
  if (output.endpoint && !/^(?:[a-z0-9.-]+|\[[0-9a-f:]+\]):[0-9]{1,5}$/i.test(output.endpoint)) throw new Error('endpoint must be a host and UDP port, for example vpn.example.com:51820.');
  if (!partial || Object.hasOwn(body, 'status')) {
    output.status = body.status ?? 'offline';
    if (!['online', 'offline', 'maintenance'].includes(output.status)) throw new Error('status is invalid.');
  }
  if (!partial || Object.hasOwn(body, 'load')) {
    output.load = Number(body.load ?? 0);
    if (!Number.isInteger(output.load) || output.load < 0 || output.load > 100) throw new Error('load must be an integer from 0 to 100.');
  }
  if (!partial || Object.hasOwn(body, 'ping')) {
    output.ping = body.ping === '' || body.ping == null ? null : Number(body.ping);
    if (output.ping !== null && (!Number.isInteger(output.ping) || output.ping < 0 || output.ping > 60000)) throw new Error('ping must be a non-negative integer.');
  }
  return output;
}

function parseSshProvisionInput(body) {
  const name = cleanText(body.name, 'Имя сервера', 80);
  const country = cleanText(body.country, 'Страна', 60);
  const code = cleanText(body.code, 'Код страны', 2).toUpperCase();
  const host = cleanText(body.host, 'Публичный IPv4', 15);
  const sshPort = parseSshPort(body.sshPort);
  const wgPort = parseWireGuardPort(body.wgPort);
  const username = cleanText(body.username, 'SSH-пользователь', 32);
  const password = body.password;
  const fingerprint = cleanText(body.fingerprint, 'SSH-отпечаток', 100);
  if (!/^[a-z]{2}$/i.test(code)) throw new Error('Код страны должен состоять из двух букв.');
  if (!publicIpv4(host)) throw new Error('Укажите публичный IPv4-адрес VPS. Локальные и служебные адреса запрещены.');
  if (!/^[a-z_][a-z0-9_-]{0,31}$/.test(username)) throw new Error('Проверьте имя SSH-пользователя.');
  if (typeof password !== 'string' || password.length < 1 || password.length > 200 || /[\r\n\0]/.test(password)) {
    throw new Error('Введите SSH-пароль длиной до 200 символов. Переносы строк не допускаются.');
  }
  if (!/^SHA256:[A-Za-z0-9+/]{43}$/.test(fingerprint)) throw new Error('Сначала получите корректный SSH-отпечаток сервера.');
  return { name, country, code, host, sshPort, wgPort, username, password, fingerprint };
}

function mapServer(row) {
  return { ...row, ping: row.ping == null ? null : Number(row.ping), load: Number(row.load) };
}

function mapUser(row) {
  return { ...row, devices: Number(row.devices) };
}

function mapPlan(row) {
  return { ...row, features: JSON.parse(row.features_json), featured: Boolean(row.featured), enabled: Boolean(row.enabled) };
}

function addActivity(kind, details) {
  db.prepare('INSERT INTO activity(id, kind, details, created_at) VALUES (?, ?, ?, ?)')
    .run(id(), kind, details, nowIso());
}

function requireAdmin(req, res, next) {
  const match = /^Bearer\s+([A-Za-z0-9_-]{32,})$/.exec(req.get('authorization') || '');
  if (!match) return reject(res, 401, 'Войдите в панель администратора.');
  const digest = tokenDigest(match[1]);
  const session = db.prepare(`SELECT sessions.token_hash, sessions.expires_at, admins.id, admins.email
    FROM sessions JOIN admins ON admins.id = sessions.admin_id WHERE sessions.token_hash = ?`).get(digest);
  if (!session || session.expires_at <= Date.now()) {
    if (session) db.prepare('DELETE FROM sessions WHERE token_hash = ?').run(digest);
    return reject(res, 401, 'Сеанс завершён. Войдите снова.');
  }
  req.admin = { id: session.id, email: session.email, tokenHash: digest };
  next();
}

app.get('/api/health', (_req, res) => res.json({ data: { status: 'ok', api: 'neos-control', vpnAdapter: 'ssh-wireguard-provisioner' } }));

app.post('/api/admin/login', (req, res) => {
  const address = req.ip || 'unknown';
  const attempt = failedLogins.get(address) || { count: 0, startedAt: Date.now() };
  if (Date.now() - attempt.startedAt > loginWindowMs) {
    attempt.count = 0;
    attempt.startedAt = Date.now();
  }
  if (attempt.count >= loginMaxAttempts) return reject(res, 429, 'Слишком много попыток. Подождите 15 минут.');

  const email = typeof req.body?.email === 'string' ? req.body.email.trim().toLowerCase() : '';
  const password = typeof req.body?.password === 'string' ? req.body.password : '';
  if (email.length > 254 || password.length > 200) {
    attempt.count += 1;
    failedLogins.set(address, attempt);
    return reject(res, 401, 'Неверная почта или пароль.');
  }
  const admin = db.prepare('SELECT id, email, password_salt, password_hash FROM admins WHERE email = ?').get(email);
  let valid = false;
  if (admin) {
    const expected = Buffer.from(admin.password_hash, 'hex');
    const actual = Buffer.from(passwordHash(password, admin.password_salt), 'hex');
    valid = expected.length === actual.length && crypto.timingSafeEqual(expected, actual);
  } else {
    // Keep response timing closer for unknown email addresses.
    passwordHash(password || 'invalid-login', crypto.createHash('sha256').update(email).digest('hex').slice(0, 32));
  }
  if (!valid) {
    attempt.count += 1;
    failedLogins.set(address, attempt);
    return reject(res, 401, 'Неверная почта или пароль.');
  }

  failedLogins.delete(address);
  const token = crypto.randomBytes(32).toString('base64url');
  const expiresAt = Date.now() + sessionDurationMs;
  db.prepare('INSERT INTO sessions(token_hash, admin_id, expires_at, created_at) VALUES (?, ?, ?, ?)')
    .run(tokenDigest(token), admin.id, expiresAt, nowIso());
  addActivity('Вход администратора', admin.email);
  return res.json({ data: { token, expiresAt, admin: { email: admin.email } } });
});

app.get('/api/admin/session', requireAdmin, (req, res) => res.json({ data: { email: req.admin.email } }));
app.post('/api/admin/logout', requireAdmin, (req, res) => {
  db.prepare('DELETE FROM sessions WHERE token_hash = ?').run(req.admin.tokenHash);
  res.json({ data: { loggedOut: true } });
});

app.get('/api/admin/overview', requireAdmin, (_req, res) => {
  const servers = db.prepare('SELECT COUNT(*) AS total, SUM(CASE WHEN status = \'online\' THEN 1 ELSE 0 END) AS online FROM servers').get();
  const users = db.prepare('SELECT COUNT(*) AS total, SUM(CASE WHEN state = \'active\' THEN 1 ELSE 0 END) AS active FROM users').get();
  const subscriptions = db.prepare('SELECT COUNT(*) AS total FROM subscriptions WHERE status = \'active\'').get();
  res.json({ data: {
    onlineServers: Number(servers.online || 0), totalServers: Number(servers.total || 0),
    activeSessions: null, totalUsers: Number(users.total || 0), activeUsers: Number(users.active || 0),
    activeSubscriptions: Number(subscriptions.total || 0), vpnAdapter: 'ssh-wireguard-provisioner',
  } });
});

app.get('/api/admin/servers', requireAdmin, (_req, res) => {
  const rows = db.prepare('SELECT * FROM servers ORDER BY created_at DESC').all().map(mapServer);
  res.json({ data: rows });
});

app.post('/api/admin/servers/ssh-probe', requireAdmin, async (req, res) => {
  const host = typeof req.body?.host === 'string' ? req.body.host.trim() : '';
  let port;
  try {
    if (!publicIpv4(host)) throw new Error('Укажите публичный IPv4-адрес VPS. Локальные и служебные адреса запрещены.');
    port = parseSshPort(req.body?.sshPort);
  } catch (error) {
    return reject(res, 400, error.message);
  }
  const limitKey = `probe:${req.ip || 'unknown'}`;
  if (!allowOperation(limitKey, 8, 10 * 60 * 1000)) return reject(res, 429, 'Слишком много проверок SSH. Подождите 10 минут.');
  try {
    const fingerprint = await probeSshHostKey(host, port);
    return res.json({ data: { host, port, fingerprint } });
  } catch (error) {
    return reject(res, 502, `Не удалось получить SSH-отпечаток: ${error.message}`);
  }
});

app.post('/api/admin/servers/provision', requireAdmin, async (req, res) => {
  let input;
  try { input = parseSshProvisionInput(req.body || {}); }
  catch (error) {
    if (req.body && typeof req.body === 'object') delete req.body.password;
    return reject(res, 400, error.message);
  }
  if (req.body && typeof req.body === 'object') delete req.body.password;

  const limitKey = `provision:${req.ip || 'unknown'}`;
  if (!allowOperation(limitKey, 3, 10 * 60 * 1000)) {
    input.password = '';
    return reject(res, 429, 'Слишком много попыток настройки VPS. Подождите 10 минут.');
  }
  const duplicate = db.prepare('SELECT id FROM servers WHERE ssh_host = ? AND wg_port = ?').get(input.host, input.wgPort);
  if (duplicate) {
    input.password = '';
    return reject(res, 409, 'Этот IP и UDP-порт уже есть в реестре.');
  }

  try {
    const observedFingerprint = await probeSshHostKey(input.host, input.sshPort);
    if (observedFingerprint !== input.fingerprint) return reject(res, 409, 'SSH-отпечаток изменился после проверки. Проверьте сервер и повторите шаг.');
    const result = await provisionWireGuard(input);
    const timestamp = nowIso();
    const serverId = id();
    const endpoint = `${input.host}:${input.wgPort}`;
    db.prepare(`INSERT INTO servers(
      id, name, country, code, endpoint, status, load, ping,
      ssh_host, ssh_port, ssh_user, ssh_fingerprint, wg_interface, wg_public_key, wg_port, provisioned_at,
      created_at, updated_at
    ) VALUES (?, ?, ?, ?, ?, 'online', 0, NULL, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`)
      .run(serverId, input.name, input.country, input.code, endpoint, input.host, input.sshPort,
        input.username, input.fingerprint, result.interface, result.publicKey, input.wgPort, timestamp, timestamp, timestamp);
    addActivity('Настроен WireGuard-узел', `${input.name} · ${input.country}`);
    return res.status(201).json({ data: mapServer(db.prepare('SELECT * FROM servers WHERE id = ?').get(serverId)) });
  } catch (error) {
    const message = error?.message || 'Не удалось настроить WireGuard на VPS.';
    console.error('VPS provisioning failed:', message.slice(0, 500));
    return reject(res, 502, message.slice(0, 2000));
  } finally {
    input.password = '';
  }
});

app.post('/api/admin/servers', requireAdmin, (req, res) => {
  try {
    const server = parseServerInput(req.body || {});
    const timestamp = nowIso();
    const serverId = id();
    db.prepare(`INSERT INTO servers(id, name, country, code, endpoint, status, load, ping, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`).run(serverId, server.name, server.country, server.code.toUpperCase(), server.endpoint, server.status, server.load, server.ping, timestamp, timestamp);
    addActivity('Добавлен узел', `${server.name} · ${server.country}`);
    res.status(201).json({ data: mapServer(db.prepare('SELECT * FROM servers WHERE id = ?').get(serverId)) });
  } catch (error) {
    reject(res, 400, error.message);
  }
});

app.patch('/api/admin/servers/:id', requireAdmin, (req, res) => {
  const old = db.prepare('SELECT * FROM servers WHERE id = ?').get(req.params.id);
  if (!old) return reject(res, 404, 'Сервер не найден.');
  try {
    const patch = parseServerInput(req.body || {}, true);
    if (old.provisioned_at) {
      const forbiddenFields = Object.keys(patch).filter((field) => !['name', 'country', 'code'].includes(field));
      if (forbiddenFields.length) throw new Error('Для установленного WireGuard-узла можно изменить только название и локацию.');
    }
    const next = { ...old, ...patch, code: (patch.code || old.code).toUpperCase(), updated_at: nowIso() };
    db.prepare(`UPDATE servers SET name = ?, country = ?, code = ?, endpoint = ?, status = ?, load = ?, ping = ?, updated_at = ? WHERE id = ?`)
      .run(next.name, next.country, next.code, next.endpoint, next.status, next.load, next.ping, next.updated_at, old.id);
    addActivity('Обновлён узел', next.name);
    res.json({ data: mapServer(db.prepare('SELECT * FROM servers WHERE id = ?').get(old.id)) });
  } catch (error) {
    reject(res, 400, error.message);
  }
});

app.delete('/api/admin/servers/:id', requireAdmin, (req, res) => {
  const server = db.prepare('SELECT id, name FROM servers WHERE id = ?').get(req.params.id);
  if (!server) return reject(res, 404, 'Сервер не найден.');
  db.prepare('DELETE FROM servers WHERE id = ?').run(server.id);
  addActivity('Удалён узел из реестра', server.name);
  res.json({ data: { deleted: true } });
});

app.get('/api/admin/users', requireAdmin, (_req, res) => {
  const rows = db.prepare('SELECT * FROM users ORDER BY created_at DESC').all().map(mapUser);
  res.json({ data: rows });
});

app.get('/api/admin/plans', requireAdmin, (_req, res) => {
  const rows = db.prepare('SELECT * FROM plans WHERE enabled = 1 ORDER BY created_at ASC').all().map(mapPlan);
  res.json({ data: rows });
});

app.get('/api/admin/subscriptions', requireAdmin, (_req, res) => {
  const rows = db.prepare(`SELECT subscriptions.*, users.name AS user_name, users.email, plans.name AS plan_name
    FROM subscriptions JOIN users ON users.id = subscriptions.user_id JOIN plans ON plans.id = subscriptions.plan_id
    ORDER BY subscriptions.expires_at ASC`).all();
  res.json({ data: rows });
});

app.get('/api/admin/activity', requireAdmin, (_req, res) => {
  const rows = db.prepare('SELECT id, kind, details, created_at FROM activity ORDER BY created_at DESC LIMIT 20').all();
  res.json({ data: rows.map((row) => ({ icon: '◇', text: `${row.kind}: ${row.details}`, time: row.created_at })) });
});

app.get('/api/admin/wireguard/status', requireAdmin, (_req, res) => {
  const configured = Number(db.prepare('SELECT COUNT(*) AS count FROM servers WHERE provisioned_at IS NOT NULL').get().count);
  res.json({ data: {
    connected: false,
    configuredServers: configured,
    message: configured
      ? `WireGuard установлен на ${configured} узле. Удалённая проверка и управление пирами ещё не подключены.`
      : 'Серверов WireGuard пока нет. Добавьте VPS через SSH в разделе «Серверы».',
  } });
});

app.use((req, res) => reject(res, 404, 'Маршрут API не найден.'));
app.use((error, _req, res, _next) => {
  if (error?.type === 'entity.too.large') return reject(res, 413, 'Запрос слишком большой.');
  if (error instanceof SyntaxError && 'body' in error) return reject(res, 400, 'Некорректный JSON.');
  console.error('Unhandled API error:', error?.message || error);
  return reject(res, 500, 'Внутренняя ошибка сервера.');
});

const host = process.env.HOST || '127.0.0.1';
const port = Number(process.env.PORT || 3000);
app.listen(port, host, () => console.log(`НЕОСЬ API listening on ${host}:${port}`));
