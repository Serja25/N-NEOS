import {installSite} from './provision/site.mjs';
import {awgScript,parseAwg,awgProfile} from './provision/awg.mjs';
import {installPhones,retireServer} from './provision/phones.mjs';
import {lookupCity} from './provision/activation-city.mjs';
import crypto from 'node:crypto';
import fs from 'node:fs';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import Database from 'better-sqlite3';
import express from 'express';
import QRCode from 'qrcode';
import ssh2 from 'ssh2';
const {Client,utils:sshUtils}=ssh2;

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
  CREATE TABLE IF NOT EXISTS wireguard_peers (
    id TEXT PRIMARY KEY,
    server_id TEXT NOT NULL REFERENCES servers(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    device_type TEXT NOT NULL DEFAULT 'mobile' CHECK(device_type IN ('mobile', 'router')),
    address TEXT NOT NULL,
    public_key TEXT NOT NULL,
    status TEXT NOT NULL CHECK(status IN ('pending', 'active', 'revoked')),
    created_at TEXT NOT NULL,
    revoked_at TEXT,
    user_id TEXT REFERENCES users(id) ON DELETE SET NULL,
    source TEXT NOT NULL DEFAULT 'qr',
    router_lan_subnet TEXT,
    last_handshake_at TEXT,
    bytes_received INTEGER NOT NULL DEFAULT 0,
    bytes_sent INTEGER NOT NULL DEFAULT 0,
    UNIQUE(server_id, public_key)
  );
  CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    plan TEXT NOT NULL DEFAULT '—',
    devices INTEGER NOT NULL DEFAULT 0 CHECK(devices >= 0),
    state TEXT NOT NULL CHECK(state IN ('active', 'pending', 'disabled')),
    created_at TEXT NOT NULL,
    updated_at TEXT,
    phone TEXT,
    avatar_url TEXT,
    password_salt TEXT,
    password_hash TEXT,
    email_verified INTEGER NOT NULL DEFAULT 0 CHECK(email_verified IN (0, 1)),
    phone_verified INTEGER NOT NULL DEFAULT 0 CHECK(phone_verified IN (0, 1))
  );
  CREATE TABLE IF NOT EXISTS user_sessions (
    access_token_hash TEXT PRIMARY KEY,
    refresh_token_hash TEXT NOT NULL UNIQUE,
    user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    access_expires_at INTEGER NOT NULL,
    refresh_expires_at INTEGER NOT NULL,
    created_at TEXT NOT NULL,
    revoked_at TEXT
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
db.exec("CREATE UNIQUE INDEX IF NOT EXISTS wireguard_peers_active_address ON wireguard_peers(server_id, address) WHERE status IN ('pending', 'active')");

const serverColumns = new Set(db.prepare('PRAGMA table_info(servers)').all().map((column) => column.name));
for (const [column, definition] of Object.entries({
  ssh_host: 'TEXT', ssh_port: 'INTEGER', ssh_user: 'TEXT', ssh_fingerprint: 'TEXT',
  wg_interface: 'TEXT', wg_public_key: 'TEXT', wg_port: 'INTEGER', awg_port: 'INTEGER', provisioned_at: 'TEXT',
})) {
  if (!serverColumns.has(column)) db.exec(`ALTER TABLE servers ADD COLUMN ${column} ${definition}`);
}
const userColumns = new Set(db.prepare('PRAGMA table_info(users)').all().map((column) => column.name));
for (const [column, definition] of Object.entries({
  updated_at: 'TEXT', phone: 'TEXT', avatar_url: 'TEXT', password_salt: 'TEXT', password_hash: 'TEXT',
  email_verified: 'INTEGER NOT NULL DEFAULT 0', phone_verified: 'INTEGER NOT NULL DEFAULT 0',
})) {
  if (!userColumns.has(column)) db.exec(`ALTER TABLE users ADD COLUMN ${column} ${definition}`);
}
const peerColumns = new Set(db.prepare('PRAGMA table_info(wireguard_peers)').all().map((column) => column.name));
for (const [column, definition] of Object.entries({
  user_id: 'TEXT REFERENCES users(id) ON DELETE SET NULL', source: "TEXT NOT NULL DEFAULT 'qr'",
  router_lan_subnet: 'TEXT', protocol: "TEXT NOT NULL DEFAULT 'wg' CHECK(protocol IN ('wg','awg'))",
  device_type: "TEXT NOT NULL DEFAULT 'mobile' CHECK(device_type IN ('mobile', 'router'))",
  last_handshake_at: 'TEXT', bytes_received: 'INTEGER NOT NULL DEFAULT 0', bytes_sent: 'INTEGER NOT NULL DEFAULT 0',
})) {
  if (!peerColumns.has(column)) db.exec(`ALTER TABLE wireguard_peers ADD COLUMN ${column} ${definition}`);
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
db.prepare('DELETE FROM user_sessions WHERE refresh_expires_at <= ? OR revoked_at IS NOT NULL').run(Date.now());
const sessionCleanup = setInterval(() => {
  db.prepare('DELETE FROM sessions WHERE expires_at <= ?').run(Date.now());
  db.prepare('DELETE FROM user_sessions WHERE refresh_expires_at <= ? OR revoked_at IS NOT NULL').run(Date.now());
}, 30 * 60 * 1000);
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
const userAccessDurationMs = 30 * 60 * 1000;
const userRefreshDurationMs = 30 * 24 * 60 * 60 * 1000;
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

function runRemoteCommand(client, command, input = '', timeoutMs = 180000, secret = '', progress = null) {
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
        try { stdout = append(stdout, chunk); progress?.(stdout); } catch (streamError) { outputError = streamError; stream.close(); }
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

function provisionVpn({ serverId, controlPublic, host, sshPort, username, password, fingerprint, wgPort, awgPort, autoPorts }) {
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
    const timeout = setTimeout(() => finish(new Error('SSH-соединение для установки превысило время ожидания.')), 630000);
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
        const script = fs.readFileSync(installerPath, 'utf8').replace(/\r/g, '')
           .replace('__CONTROL_PUBLIC__',controlPublic)
          .replace('__CONTROL_ID__',serverId)
          .replace('__CONTROL_PY__',()=>fs.readFileSync(path.join(here,'provision','issue.py'),'utf8').replace(/\r/g,'').replace("return 'ready'", "Path('/run/neos-"+serverId+".ready').touch()\n        return 'ready'"))
          .replace('__CONTROL_AWG__',()=>fs.readFileSync(path.join(here,'provision','awg.sh'),'utf8').replace(/\r/g,''))
          .replace('__WG_PORT__', String(wgPort))
          .replace('__AWG_PORT__', String(awgPort))
          .replace('__AUTO__', autoPorts ? '1' : '0');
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
        let check;
        const result = await runRemoteCommand(client, command, input, 600000, password, text=>{
          const m=text.match(/^NEOS_CONTROL:([A-Za-z0-9+/]{43}=)\r?$/m);
          if(m&&!check)check=controlRequest({id:serverId,ssh_host:host,ssh_port:sshPort,
            ssh_fingerprint:fingerprint,wg_public_key:m[1]},'check').catch(()=>null);
        });
        if (result.code !== 0) {
          const detail = result.stderr.split('\n').find(line => line.startsWith('NEOS_ERROR:'))?.slice(11);
          throw new Error(detail ? `Настройка остановлена: ${detail}` : 'Установка VPN прервана. Проверьте доступность пакетов, сети и права SSH.');
        }
        const marker = result.stdout.split(/\r?\n/).find((line) => line.startsWith('NEOS_RESULT:'));
        if (!marker) throw new Error('Установка завершилась без подтверждения результата.');
        let details;
        try { details = JSON.parse(Buffer.from(marker.slice('NEOS_RESULT:'.length), 'base64').toString('utf8')); }
        catch { throw new Error('Сервер вернул некорректное подтверждение установки.'); }
        if (details.interface !== 'neos0' || !/^[A-Za-z0-9+/]{43}=$/.test(details.publicKey || '')) throw new Error('Не удалось проверить результат установки WireGuard.');
        const valid = value => Number.isInteger(value) && value >= 1 && value <= 65535;
        if (!valid(details.port) || (awgPort ? !valid(details.awgPort) : details.awgPort !== 0)
          || details.port === details.awgPort || (!autoPorts && (details.port !== wgPort || details.awgPort !== awgPort))) {
          throw new Error('VPS не подтвердил порты VPN.');
        }
        if(!check || await check!=='ready')throw Error('Ключ управления не подтверждён.');
        clearTimeout(timeout);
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

function runWireGuardAdminCommand(server, password, script) {
  return new Promise((resolve, reject) => {
    const client = new Client();
    let finished = false;
    let timeout;
    const finish = (error, result) => {
      if (finished) return;
      finished = true;
      clearTimeout(timeout);
      client.end();
      if (error) reject(error);
      else resolve(result);
    };
    timeout = setTimeout(() => finish(new Error('SSH-команда управления WireGuard превысила время ожидания.')), 30000);
    timeout.unref();
    client.on('error', (error) => { clearTimeout(timeout); finish(error); });
    client.on('ready', async () => {
      try {
        const identity = await runRemoteCommand(client, 'id -u', '', 10000);
        if (identity.code !== 0 || !/^\s*\d+\s*$/.test(identity.stdout)) throw new Error('Не удалось определить права SSH-пользователя.');
        let command = 'bash -s';
        let input = script;
        if (identity.stdout.trim() !== '0') {
          const passwordlessSudo = await runRemoteCommand(client, 'sudo -n true', '', 10000);
          if (passwordlessSudo.code === 0) {
            command = 'sudo -n bash -s';
          } else {
            command = "sudo -S -p '' bash -s";
            input = `${password}\n${script}`;
          }
        }
        const result = await runRemoteCommand(client, command, input, 25000, password);
        if (result.code !== 0) {
          const detail = (result.stderr || result.stdout).trim().slice(-1200);
          throw new Error(detail || 'Команда управления WireGuard завершилась с ошибкой.');
        }
        finish(null, result);
      } catch (error) {
        clearTimeout(timeout);
        finish(error);
      }
    });
    try {
      client.connect({
        host: server.ssh_host, port: server.ssh_port || 22, username: server.ssh_user,
        password, readyTimeout: 15000, keepaliveInterval: 10000, keepaliveCountMax: 3,
        hostVerifier: (hostKey, callback) => callback(sshFingerprint(hostKey) === server.ssh_fingerprint),
      });
    } catch (error) {
      clearTimeout(timeout);
      finish(error);
    }
  });
}

async function runAwg(server, password, operation, args) {
  try {
    const {stdout}=await runWireGuardAdminCommand(server,password,awgScript(operation,args));
    if (['add','remove'].includes(operation) && stdout.trim() !== 'NEOS_OK') throw Error();
    return stdout;
  } catch {
    throw Error('Ошибка AmneziaWG. Проверьте SSH, контейнер amnezia-awg2 и интерфейс awg0.');
  }
}

function makeWireGuardClientKeys() {
  const privateBytes = crypto.randomBytes(32);
  privateBytes[0] &= 248;
  privateBytes[31] &= 127;
  privateBytes[31] |= 64;
  const privateKeyObject = crypto.createPrivateKey({
    key: Buffer.concat([Buffer.from('302e020100300506032b656e04220420', 'hex'), privateBytes]),
    format: 'der',
    type: 'pkcs8',
  });
  const publicBytes = crypto.createPublicKey(privateKeyObject).export({ format: 'der', type: 'spki' }).subarray(-32);
  return { privateKey: privateBytes.toString('base64'), publicKey: publicBytes.toString('base64') };
}

function parseRouterLanSubnet(value) {
  const raw = typeof value === 'string' ? value.trim() : '';
  const match = raw.match(/^(\d{1,3}(?:\.\d{1,3}){3})\/(\d{1,2})$/);
  if (!match) throw new Error('Укажите подсеть домашней сети роутера, например 192.168.1.0/24.');
  const octets = match[1].split('.').map(Number);
  if (octets.some((octet) => octet < 0 || octet > 255)) throw new Error('Проверьте IPv4-подсеть роутера.');
  const prefix = Number(match[2]);
  if (prefix < 8 || prefix > 30) throw new Error('Для локальной сети укажите маску от /8 до /30.');
  const [first, second] = octets;
  const isPrivate = first === 10 || (first === 172 && second >= 16 && second <= 31) || (first === 192 && second === 168);
  if (!isPrivate) throw new Error('Укажите локальную частную IPv4-подсеть роутера.');

  const address = octets.reduce((result, octet) => ((result << 8) | octet) >>> 0, 0);
  const mask = (0xffffffff << (32 - prefix)) >>> 0;
  const network = (address & mask) >>> 0;
  const networkText = [24, 16, 8, 0].map((shift) => (network >>> shift) & 255).join('.');
  const commonPrefix = Math.min(prefix, 24);
  const commonMask = (0xffffffff << (32 - commonPrefix)) >>> 0;
  const overlapsWireGuard = ((network & commonMask) >>> 0) === ((0x0a4d0000 & commonMask) >>> 0);
  if (overlapsWireGuard) throw new Error('Локальная подсеть не должна пересекаться с VPN-подсетью 10.77.0.0/24.');
  return `${networkText}/${prefix}`;
}

function cidrsOverlap(firstCidr, secondCidr) {
  const parse = (cidr) => {
    const [ip, prefixText] = cidr.split('/');
    const address = ip.split('.').map(Number).reduce((result, octet) => ((result << 8) | octet) >>> 0, 0);
    return { address, prefix: Number(prefixText) };
  };
  const first = parse(firstCidr);
  const second = parse(secondCidr);
  const prefix = Math.min(first.prefix, second.prefix);
  const mask = prefix === 0 ? 0 : (0xffffffff << (32 - prefix)) >>> 0;
  return ((first.address & mask) >>> 0) === ((second.address & mask) >>> 0);
}

const issueSocket = path.join(dataDirectory,'neos-mobile.sock');
const controlDirectory = path.join(dataDirectory,'control');
fs.mkdirSync(controlDirectory,{recursive:true,mode:0o700});
function controlPath(id) {
  if(!/^[a-f0-9-]{36}$/.test(id))return null;
  return path.join(controlDirectory,id+'.key');
}
function remoteManaged(server) {
  const file=controlPath(server?.id);
  return Boolean(file && server.ssh_fingerprint && server.wg_public_key && server.ssh_host && fs.existsSync(file));
}
async function controlRequest(server,op,args={}) {
  const client=new Client();
  try {
    await new Promise((resolve,reject)=>{
      client.on('error',reject).once('close',()=>reject(Error())).once('ready',resolve);
      client.connect({host:server.ssh_host,port:server.ssh_port||22,username:'root',
        privateKey:fs.readFileSync(controlPath(server.id)),readyTimeout:6500,
        hostVerifier:key=>sshFingerprint(key)===server.ssh_fingerprint});
    });
    const data=JSON.stringify({...args,server:server.wg_public_key,op})+'\n';
    const reply=await runRemoteCommand(client,'neos-control',data,op.endsWith('-status')?7000:20000);
    if(reply.code!==0) throw Error();
    const {result}=JSON.parse(reply.stdout);
    if(typeof result!=='string'||(op==='check'?result!=='ready':
      !['info','wg-status','awg-status'].includes(op)&&result.trim()!=='NEOS_OK'))throw Error();
    return result;
  } catch {
    throw Error('Нет подтверждения от службы НЕОСЬ. Проверьте доступность VPS и ключ управления.');
  } finally {client.end();}
}
function managedMobile(server) {
  if(remoteManaged(server)) return true;
  return Boolean(server && server.ssh_host===process.env.NEOS_MOBILE_HOST &&
    server.wg_public_key && server.wg_public_key===process.env.NEOS_MOBILE_KEY);
}
function issueMobile(server, op, args={}) {
  if(remoteManaged(server))return controlRequest(server,op,args);
  if (!managedMobile(server)) throw Error('Сервер не настроен для автоматической выдачи.');
  return new Promise((resolve,reject)=>{
    const socket=net.createConnection(issueSocket);
    const fail=()=>{socket.destroy();reject(Error('Служба управления VPN не выполнила операцию. Проверьте состояние профиля на VPS.'));};
    let text='';
    socket.setEncoding('utf8');
    socket.setTimeout(18000,fail);
    socket.on('error',fail);
    socket.once('connect',()=>socket.write(JSON.stringify({...args,server:server.wg_public_key,op})+'\n'));
    socket.on('data',part=>{text+=part;if(text.length>131072)fail();});
    socket.on('end',()=>{
      try {
        const {result}=JSON.parse(text);
        if(typeof result!=='string'||(!['info','wg-status','awg-status'].includes(op)&&result.trim()!=='NEOS_OK'))return fail();
        resolve(result);
      } catch {fail();}
    });
  });
}

function parsePeerRequest(body, automatic=false) {
  const name = cleanText(body.name, 'Имя устройства', 60);
  const selection = String(body.deviceType ?? 'mobile').trim();
  const protocol = selection.startsWith('awg-') ? 'awg' : 'wg';
  const deviceType = selection.replace(/^awg-/, '');
  if (!['mobile', 'router'].includes(deviceType)) throw new Error('Выберите телефон или роутер.');
  const routerLanSubnet = protocol === 'wg' && deviceType === 'router' ? parseRouterLanSubnet(body.routerLanSubnet) : null;
  // A mobile WireGuard QR can be handed out before the owner is known.
  const scanLater = selection === 'mobile' && !body.ownerEmail && !body.ownerName;
  const { ownerName, ownerEmail } = scanLater
    ? {ownerName:null,ownerEmail:null}
    : parsePeerOwner(body);
  const password = automatic ? null : body.password;
  if (!automatic && (typeof password !== 'string' || password.length < 1 || password.length > 200 || /[\r\n\0]/.test(password))) {
    throw new Error('Введите SSH-пароль сервера. Пароль нужен только для этой операции.');
  }
  return { name, protocol, deviceType, routerLanSubnet, ownerName, ownerEmail, password };
}

function parsePeerOwner(body) {
  const ownerName = cleanText(body.ownerName, 'Имя пользователя', 80);
  const ownerEmail = typeof body.ownerEmail === 'string' ? body.ownerEmail.trim().toLowerCase() : '';
  if (ownerEmail.length > 254 || !/^\S+@\S+\.\S+$/.test(ownerEmail)) throw new Error('Укажите корректный email владельца профиля.');
  return { ownerName, ownerEmail };
}

function resolvePeerOwner(name, email, renamePending = true) {
  const existing = db.prepare('SELECT * FROM users WHERE email = ?').get(email);
  if (existing) {
    if (existing.state === 'disabled') throw new Error('Этот аккаунт отключён. Выберите другой email.');
    if (renamePending && existing.state === 'pending' && !existing.password_hash) {
      db.prepare('UPDATE users SET name = ?, updated_at = ? WHERE id = ?').run(name, nowIso(), existing.id);
      return { user: db.prepare('SELECT * FROM users WHERE id = ?').get(existing.id), created: false };
    }
    return { user: existing, created: false };
  }
  const userId = id();
  const timestamp = nowIso();
  db.prepare(`INSERT INTO users(id, name, email, plan, devices, state, created_at, updated_at, email_verified, phone_verified)
    VALUES (?, ?, ?, '—', 0, 'pending', ?, ?, 0, 0)`).run(userId, name, email, timestamp, timestamp);
  return { user: db.prepare('SELECT * FROM users WHERE id = ?').get(userId), created: true };
}

function peerConnectionState(lastHandshakeAt) {
  if (!lastHandshakeAt) return 'never';
  const ageMs = Date.now() - Date.parse(lastHandshakeAt);
  if (!Number.isFinite(ageMs) || ageMs < 0) return 'unknown';
  return ageMs <= 180000 ? 'recent' : 'previous';
}

function mapPeer(row) {
  return {
    ...row,
    qr_scan: row.source === 'qr' ? phones.qrStatus(row.id) : undefined,
    delivery: row.source === 'iphone' ? phones.status(row.id) : undefined,
    bytes_received: Number(row.bytes_received || 0),
    bytes_sent: Number(row.bytes_sent || 0),
    connection_state: row.status === 'revoked' ? 'revoked' : peerConnectionState(row.last_handshake_at),
  };
}

function recalculateUserDevices(userId) {
  if (!userId) return;
  const activeDevices = Number(db.prepare("SELECT COUNT(*) AS count FROM wireguard_peers WHERE user_id = ? AND status = 'active'").get(userId).count);
  db.prepare('UPDATE users SET devices = ?, updated_at = ? WHERE id = ?').run(activeDevices, nowIso(), userId);
}

function readWireGuardPeerStatus(output) {
  const handshakeMarker = 'NEOS_HANDSHAKES';
  const transferMarker = 'NEOS_TRANSFERS';
  const handshakeStart = output.indexOf(handshakeMarker);
  const transferStart = output.indexOf(transferMarker);
  if (handshakeStart < 0 || transferStart < 0 || transferStart <= handshakeStart) {
    throw new Error('VPS вернул неполные данные о соединениях WireGuard.');
  }
  const handshakes = new Map();
  const transfers = new Map();
  for (const line of output.slice(handshakeStart + handshakeMarker.length, transferStart).split(/\r?\n/)) {
    const [key, timestamp] = line.trim().split(/\s+/);
    if (!key || !/^\d+$/.test(timestamp || '')) continue;
    handshakes.set(safePeerKey(key), Number(timestamp));
  }
  for (const line of output.slice(transferStart + transferMarker.length).split(/\r?\n/)) {
    const [key, received, sent] = line.trim().split(/\s+/);
    if (!key || !/^\d+$/.test(received || '') || !/^\d+$/.test(sent || '')) continue;
    transfers.set(safePeerKey(key), { received: Number(received), sent: Number(sent) });
  }
  return { handshakes, transfers };
}

function peerAddress(serverId) {
  const rows = db.prepare("SELECT address FROM wireguard_peers WHERE server_id = ? AND status IN ('pending', 'active')").all(serverId);
  const used = new Set(rows.map((row) => row.address));
  for (let host = 2; host <= 254; host += 1) {
    const address = `10.77.0.${host}`;
    if (!used.has(address)) return address;
  }
  throw new Error('На сервере закончились свободные адреса устройств.');
}

function safePeerKey(value) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$/.test(value)) {
    throw new Error('Не удалось проверить публичный ключ устройства.');
  }
  return value;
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
  const mode = body.installMode ?? 'wg';
  if (!['both','wg'].includes(mode)) throw new Error('Выберите режим установки VPN.');
  const autoPorts = body.portMode === 'auto';
  if (body.portMode != null && !['auto','manual'].includes(body.portMode)) throw new Error('Проверьте режим выбора портов.');
  const wgPort = autoPorts ? 28761 : parseWireGuardPort(body.wgPort);
  const awgPort = mode === 'both' ? (autoPorts ? 5858 : Number(body.awgPort)) : 0;
  if (mode === 'both' && (!Number.isInteger(awgPort) || awgPort < 1 || awgPort > 65535 || awgPort === wgPort)) {
    throw new Error('Выберите разные UDP-порты от 1 до 65535 для WG и AWG.');
  }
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
  return { name, country, code, host, sshPort, wgPort, awgPort, autoPorts, username, password, fingerprint };
}

function mapServer(row) {
  return { ...row, automaticIssue:managedMobile(row), ping: row.ping == null ? null : Number(row.ping), load: Number(row.load) };
}

function mapUser(row) {
  const activeDevices = Number(row.active_devices ?? row.devices);
  let connectionState = 'no_device';
  if (activeDevices > 0) {
    connectionState = row.last_handshake_at ? peerConnectionState(row.last_handshake_at) : 'never';
  }
  return {
    ...row,
    devices: Number(row.devices),
    active_devices: activeDevices,
    qr_profiles: Number(row.qr_profiles || 0),
    connection_state: connectionState,
  };
}

function publicUser(row) {
  return {
    id: row.id,
    email: row.email,
    name: row.name,
    phone: row.phone || null,
    avatar_url: row.avatar_url || null,
    email_verified: Boolean(row.email_verified),
    phone_verified: Boolean(row.phone_verified),
    is_active: row.state === 'active',
    created_at: row.created_at,
    updated_at: row.updated_at || row.created_at,
  };
}

function parseUserRegistration(body) {
  const email = typeof body.email === 'string' ? body.email.trim().toLowerCase() : '';
  if (email.length > 254 || !/^\S+@\S+\.\S+$/.test(email)) throw new Error('Укажите корректный адрес электронной почты.');
  const name = cleanText(body.name, 'Имя', 80);
  const password = body.password;
  if (typeof password !== 'string' || password.length < 8 || password.length > 200 || /[\r\n\0]/.test(password)
    || !/[a-z]/.test(password) || !/[A-Z]/.test(password) || !/\d/.test(password)) {
    throw new Error('Пароль: минимум 8 символов, заглавная и строчная латинские буквы и цифра.');
  }
  const phone = body.phone == null || body.phone === '' ? null : cleanText(body.phone, 'Телефон', 32);
  return { email, name, password, phone };
}

function createUserSession(userId) {
  const accessToken = crypto.randomBytes(32).toString('base64url');
  const refreshToken = crypto.randomBytes(48).toString('base64url');
  const createdAt = nowIso();
  const accessExpiresAt = Date.now() + userAccessDurationMs;
  const refreshExpiresAt = Date.now() + userRefreshDurationMs;
  db.prepare(`INSERT INTO user_sessions(
    access_token_hash, refresh_token_hash, user_id, access_expires_at, refresh_expires_at, created_at
  ) VALUES (?, ?, ?, ?, ?, ?)`).run(
    tokenDigest(accessToken), tokenDigest(refreshToken), userId,
    accessExpiresAt, refreshExpiresAt, createdAt,
  );
  return { access_token: accessToken, refresh_token: refreshToken, expires_at: accessExpiresAt };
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

function requireUser(req, res, next) {
  const match = /^Bearer\s+([A-Za-z0-9_-]{32,})$/.exec(req.get('authorization') || '');
  if (!match) return reject(res, 401, 'Войдите в аккаунт НЕОСЬ.');
  const accessHash = tokenDigest(match[1]);
  const session = db.prepare(`SELECT user_sessions.access_expires_at, users.*
    FROM user_sessions JOIN users ON users.id = user_sessions.user_id
    WHERE user_sessions.access_token_hash = ? AND user_sessions.revoked_at IS NULL`).get(accessHash);
  if (!session || session.access_expires_at <= Date.now() || session.state !== 'active') {
    return reject(res, 401, 'Сеанс завершён. Войдите снова.');
  }
  req.user = publicUser(session);
  next();
}

const changingUsers=new Set();
const phones = installPhones(app, db, requireAdmin, allowOperation, parsePeerOwner, lookupCity, dataDirectory, {
  busy:changingUsers, managed:managedMobile, recount:recalculateUserDevices,
  remove:(server,peer)=>issueMobile(server,peer.protocol==='awg'?'awg-remove':'wg-remove',
    {pub:safePeerKey(peer.public_key),addr:peer.address,lan:peer.router_lan_subnet})
});
installSite({app,db,limit:allowOperation,keys:makeWireGuardClientKeys,address:peerAddress,
  managed:managedMobile,issue:(...args)=>issueMobile(...args),phones,owner:resolvePeerOwner,
  recount:recalculateUserDevices,activity:addActivity});


app.get('/api/health', (_req, res) => res.json({ data: { status: 'ok', api: 'neos-control', vpnAdapter: 'ssh-wireguard-provisioner' } }));

app.post('/api/v1/auth/register', (req, res) => {
  const limitKey = `user-register:${req.ip || 'unknown'}`;
  if (!allowOperation(limitKey, 5, 60 * 60 * 1000)) return reject(res, 429, 'Слишком много регистраций. Попробуйте позже.');
  let input;
  try { input = parseUserRegistration(req.body || {}); }
  catch (error) {
    if (req.body && typeof req.body === 'object') delete req.body.password;
    return reject(res, 400, error.message);
  }
  if (req.body && typeof req.body === 'object') delete req.body.password;
  const existingUser = db.prepare('SELECT id, state, password_hash FROM users WHERE email = ?').get(input.email);
  if (existingUser && !(existingUser.state === 'pending' && !existingUser.password_hash)) {
    input.password = '';
    return reject(res, 409, 'Аккаунт с таким email уже существует.');
  }
  const userId = existingUser?.id || id();
  const timestamp = nowIso();
  const salt = crypto.randomBytes(16).toString('hex');
  const passwordDigest = passwordHash(input.password, salt);
  try {
    if (existingUser) {
      db.prepare(`UPDATE users SET name = ?, state = 'active', updated_at = ?, phone = ?, password_salt = ?, password_hash = ?
        WHERE id = ? AND state = 'pending' AND password_hash IS NULL`)
        .run(input.name, timestamp, input.phone, salt, passwordDigest, userId);
    } else {
      db.prepare(`INSERT INTO users(
        id, name, email, plan, devices, state, created_at, updated_at, phone, password_salt, password_hash,
        email_verified, phone_verified
      ) VALUES (?, ?, ?, '—', 0, 'active', ?, ?, ?, ?, ?, 0, 0)`)
        .run(userId, input.name, input.email, timestamp, timestamp, input.phone, salt, passwordDigest);
    }
    const tokens = createUserSession(userId);
    const user = publicUser(db.prepare('SELECT * FROM users WHERE id = ?').get(userId));
    addActivity('Создан аккаунт пользователя', `${user.name} · ${user.email}`);
    return res.status(201).json({ user, ...tokens });
  } catch (error) {
    if (String(error?.message || '').includes('UNIQUE constraint failed: users.email')) {
      return reject(res, 409, 'Аккаунт с таким email уже существует.');
    }
    throw error;
  } finally {
    input.password = '';
  }
});

app.post('/api/v1/auth/login', (req, res) => {
  const address = req.ip || 'unknown';
  const limitKey = `user-login:${address}`;
  if (!allowOperation(limitKey, 12, 15 * 60 * 1000)) return reject(res, 429, 'Слишком много попыток входа. Подождите 15 минут.');
  const email = typeof req.body?.email === 'string' ? req.body.email.trim().toLowerCase() : '';
  const password = typeof req.body?.password === 'string' ? req.body.password : '';
  if (req.body && typeof req.body === 'object') delete req.body.password;
  if (email.length > 254 || password.length > 200) return reject(res, 401, 'Неверная почта или пароль.');
  const user = db.prepare('SELECT * FROM users WHERE email = ?').get(email);
  let valid = false;
  if (user?.password_salt && user.password_hash) {
    const expected = Buffer.from(user.password_hash, 'hex');
    const actual = Buffer.from(passwordHash(password, user.password_salt), 'hex');
    valid = expected.length === actual.length && crypto.timingSafeEqual(expected, actual);
  } else {
    passwordHash(password || 'invalid-login', crypto.createHash('sha256').update(email).digest('hex').slice(0, 32));
  }
  if (!valid || user.state !== 'active') return reject(res, 401, 'Неверная почта или пароль.');
  db.prepare('DELETE FROM user_sessions WHERE user_id = ? AND revoked_at IS NOT NULL').run(user.id);
  const tokens = createUserSession(user.id);
  return res.json({ user: publicUser(user), ...tokens });
});

app.post('/api/v1/auth/refresh', (req, res) => {
  const refreshToken = req.body?.refresh_token;
  if (typeof refreshToken !== 'string' || !/^[A-Za-z0-9_-]{32,}$/.test(refreshToken)) {
    return reject(res, 401, 'Сеанс завершён. Войдите снова.');
  }
  const refreshHash = tokenDigest(refreshToken);
  const session = db.prepare(`SELECT user_sessions.*, users.* FROM user_sessions
    JOIN users ON users.id = user_sessions.user_id
    WHERE user_sessions.refresh_token_hash = ? AND user_sessions.revoked_at IS NULL`).get(refreshHash);
  if (!session || session.refresh_expires_at <= Date.now() || session.state !== 'active') {
    return reject(res, 401, 'Сеанс завершён. Войдите снова.');
  }
  const accessToken = crypto.randomBytes(32).toString('base64url');
  const nextRefreshToken = crypto.randomBytes(48).toString('base64url');
  const accessExpiresAt = Date.now() + userAccessDurationMs;
  const refreshExpiresAt = Date.now() + userRefreshDurationMs;
  const updated = db.prepare(`UPDATE user_sessions SET access_token_hash = ?, refresh_token_hash = ?,
    access_expires_at = ?, refresh_expires_at = ?, created_at = ?
    WHERE refresh_token_hash = ? AND revoked_at IS NULL`).run(
    tokenDigest(accessToken), tokenDigest(nextRefreshToken), accessExpiresAt, refreshExpiresAt, nowIso(), refreshHash,
  );
  if (updated.changes !== 1) return reject(res, 401, 'Сеанс уже обновлён. Войдите снова.');
  return res.json({
    user: publicUser(session), access_token: accessToken,
    refresh_token: nextRefreshToken, expires_at: accessExpiresAt,
  });
});

app.post('/api/v1/auth/logout', (req, res) => {
  const refreshToken = req.body?.refresh_token;
  if (typeof refreshToken === 'string' && /^[A-Za-z0-9_-]{32,}$/.test(refreshToken)) {
    db.prepare('UPDATE user_sessions SET revoked_at = ? WHERE refresh_token_hash = ? AND revoked_at IS NULL')
      .run(nowIso(), tokenDigest(refreshToken));
  }
  return res.json({ success: true });
});

app.get('/api/v1/user/profile', requireUser, (req, res) => res.json({ user: req.user }));

app.patch('/api/v1/user/profile', requireUser, (req, res) => {
  const current = db.prepare('SELECT * FROM users WHERE id = ?').get(req.user.id);
  let name = current.name;
  let phone = current.phone;
  let avatarUrl = current.avatar_url;
  try {
    if (Object.hasOwn(req.body || {}, 'name')) name = cleanText(req.body.name, 'Имя', 80);
    if (Object.hasOwn(req.body || {}, 'phone')) phone = req.body.phone == null || req.body.phone === '' ? null : cleanText(req.body.phone, 'Телефон', 32);
    if (Object.hasOwn(req.body || {}, 'avatar_url')) {
      avatarUrl = req.body.avatar_url == null || req.body.avatar_url === '' ? null : cleanText(req.body.avatar_url, 'Ссылка на аватар', 1000);
      if (avatarUrl && !/^https:\/\//i.test(avatarUrl)) throw new Error('Ссылка на аватар должна начинаться с https://.');
    }
  } catch (error) { return reject(res, 400, error.message); }
  db.prepare('UPDATE users SET name = ?, phone = ?, avatar_url = ?, updated_at = ? WHERE id = ?')
    .run(name, phone, avatarUrl, nowIso(), current.id);
  return res.json({ user: publicUser(db.prepare('SELECT * FROM users WHERE id = ?').get(current.id)) });
});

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
  const rows = db.prepare('SELECT * FROM servers ORDER BY created_at DESC').all().map(row=>({...mapServer(row),automaticIssue:managedMobile(row)}));
  res.json({ data: rows });
});

app.get('/api/admin/servers/:id/peers', requireAdmin, (req, res) => {
  const server = db.prepare('SELECT id FROM servers WHERE id = ?').get(req.params.id);
  if (!server) return reject(res, 404, 'Сервер не найден.');
  const rows = db.prepare(`SELECT wireguard_peers.id, wireguard_peers.server_id, wireguard_peers.name,
      wireguard_peers.device_type, wireguard_peers.protocol, wireguard_peers.address, wireguard_peers.status, wireguard_peers.source,
      wireguard_peers.created_at, wireguard_peers.revoked_at, wireguard_peers.router_lan_subnet, wireguard_peers.last_handshake_at,
      wireguard_peers.bytes_received, wireguard_peers.bytes_sent,
      users.name AS user_name, users.email AS user_email, users.state AS user_state
    FROM wireguard_peers LEFT JOIN users ON users.id = wireguard_peers.user_id
    WHERE wireguard_peers.server_id = ? ORDER BY wireguard_peers.created_at DESC`).all(server.id).map(mapPeer);
  return res.json({ data: rows });
});

app.patch('/api/admin/servers/:id/peers/:peerId/owner', requireAdmin, (req, res) => {
  const server = db.prepare('SELECT id, name FROM servers WHERE id = ?').get(req.params.id);
  if (!server) return reject(res, 404, 'Сервер не найден.');
  const peer = db.prepare('SELECT * FROM wireguard_peers WHERE id = ? AND server_id = ?').get(req.params.peerId, server.id);
  if (!peer) return reject(res, 404, 'Устройство не найдено.');
  if (peer.user_id && req.body?.onlyUnassigned === true) {
    return reject(res,409,'Профиль уже привязан. Обновите список пользователей.');
  }
  let ownerInput;
  try { ownerInput = parsePeerOwner(req.body || {}); }
  catch (error) { return reject(res, 400, error.message); }
  let ownerResult;
  try {
    ownerResult = resolvePeerOwner(ownerInput.ownerName, ownerInput.ownerEmail);
    const previousOwnerId = peer.user_id;
    db.transaction(() => {
      db.prepare('UPDATE wireguard_peers SET user_id = ? WHERE id = ?').run(ownerResult.user.id, peer.id);
      if (previousOwnerId && previousOwnerId !== ownerResult.user.id) recalculateUserDevices(previousOwnerId);
      recalculateUserDevices(ownerResult.user.id);
    })();
    addActivity('Привязан QR-профиль к пользователю', `${peer.name} · ${ownerResult.user.email} · ${server.name}`);
    return res.json({ data: { peerId: peer.id, userId: ownerResult.user.id, userName: ownerResult.user.name, userEmail: ownerResult.user.email, userState: ownerResult.user.state } });
  } catch (error) {
    if (ownerResult?.created) {
      db.prepare("DELETE FROM users WHERE id = ? AND state = 'pending' AND password_hash IS NULL AND NOT EXISTS (SELECT 1 FROM wireguard_peers WHERE user_id = users.id) AND NOT EXISTS (SELECT 1 FROM phones WHERE email = users.email AND token_hash IS NOT NULL)").run(ownerResult.user.id);
    }
    return reject(res, 400, error.message || 'Не удалось назначить владельца профиля.');
  }
});

app.post('/api/admin/servers/:id/peers/status', requireAdmin, async (req, res) => {
  const server = db.prepare('SELECT * FROM servers WHERE id = ?').get(req.params.id);
  if (!server) return reject(res, 404, 'Сервер не найден.');
  let password = managedMobile(server) ? null : req.body?.password;
  if (!managedMobile(server) && (typeof password !== 'string' || password.length < 1 || password.length > 200 || /[\r\n\0]/.test(password))) {
    if (req.body && typeof req.body === 'object') delete req.body.password;
    return reject(res, 400, 'Введите SSH-пароль VPS для проверки текущих подключений.');
  }
  if (req.body && typeof req.body === 'object') delete req.body.password;
  if (!server.provisioned_at || !server.ssh_fingerprint) return reject(res, 409, 'WireGuard ещё не настроен на этом VPS.');
  const limitKey = `peer-status:${server.id}:${req.admin.id}`;
  if (!allowOperation(limitKey, 30, 60 * 60 * 1000)) return reject(res, 429, 'Слишком много проверок подключений. Подождите час.');
  try {
    const observedFingerprint = managedMobile(server) ? server.ssh_fingerprint : await probeSshHostKey(server.ssh_host, server.ssh_port || 22);
    if (observedFingerprint !== server.ssh_fingerprint) throw new Error('SSH-отпечаток изменился. Сверьте его с консолью VPS.');
    const iface = server.wg_interface || 'neos0';
    if (!/^[A-Za-z0-9_.-]{1,15}$/.test(iface)) throw new Error('В настройках VPS указан некорректный интерфейс WireGuard.');
    const script = `set -Eeuo pipefail\nIFACE='${iface}'\nwg show "$IFACE" >/dev/null 2>&1 || { echo 'Интерфейс WireGuard не запущен.' >&2; exit 32; }\nprintf 'NEOS_HANDSHAKES\\n'\nwg show "$IFACE" latest-handshakes\nprintf 'NEOS_TRANSFERS\\n'\nwg show "$IFACE" transfer`;
    const output = managedMobile(server) ? {stdout:await issueMobile(server,'wg-status')} : await runWireGuardAdminCommand(server, password, script);
    const status = readWireGuardPeerStatus(output.stdout);
    const rows = db.prepare("SELECT id, protocol, public_key FROM wireguard_peers WHERE server_id = ? AND status = 'active'").all(server.id);
    const awgStatus = rows.some(p => p.protocol === 'awg')
      ? readWireGuardPeerStatus(managedMobile(server) ? await issueMobile(server,'awg-status') : await runAwg(server,password,'status')) : null;
    const updateStatus = db.prepare('UPDATE wireguard_peers SET last_handshake_at = ?, bytes_received = ?, bytes_sent = ? WHERE id = ?');
    db.transaction(() => {
      for (const peer of rows) {
        const current = peer.protocol === 'awg' ? awgStatus : status;
        const timestamp = current.handshakes.get(peer.public_key);
        const transfer = current.transfers.get(peer.public_key);
        const lastHandshakeAt = timestamp && timestamp > 0 ? new Date(timestamp * 1000).toISOString() : null;
        updateStatus.run(lastHandshakeAt, transfer?.received || 0, transfer?.sent || 0, peer.id);
      }
    })();
    const peers = db.prepare(`SELECT wireguard_peers.id, wireguard_peers.server_id, wireguard_peers.name,
        wireguard_peers.device_type, wireguard_peers.protocol, wireguard_peers.address, wireguard_peers.status, wireguard_peers.source,
        wireguard_peers.created_at, wireguard_peers.revoked_at, wireguard_peers.router_lan_subnet, wireguard_peers.last_handshake_at,
        wireguard_peers.bytes_received, wireguard_peers.bytes_sent,
        users.name AS user_name, users.email AS user_email, users.state AS user_state
      FROM wireguard_peers LEFT JOIN users ON users.id = wireguard_peers.user_id
      WHERE wireguard_peers.server_id = ? ORDER BY wireguard_peers.created_at DESC`).all(server.id).map(mapPeer);
    return res.json({ data: peers });
  } catch (error) {
    console.error('WireGuard peer status check failed:', String(error?.message || error).slice(0, 500));
    return reject(res, 502, `Не удалось проверить подключения: ${String(error?.message || 'ошибка SSH').slice(0, 1200)}`);
  } finally {
    password = '';
  }
});

app.post('/api/admin/servers/:id/peers', requireAdmin, async (req, res) => {
  const server = db.prepare('SELECT * FROM servers WHERE id = ?').get(req.params.id);
  const automatic = managedMobile(server);
  let input;
  try {
    const body = req.body || {};
    if (['iphone','awg-iphone'].includes(body.deviceType)) {
      const phone = phones.recipient(body.phoneId);
      if (!phone) throw new Error('Сначала привяжите iPhone и выберите его в списке.');
      input = parsePeerRequest({...body, deviceType:body.deviceType === 'awg-iphone' ? 'awg-mobile' : 'mobile', ownerName:phone.owner_name, ownerEmail:phone.email},automatic);
      input.phone = phone;
    } else {
      input = parsePeerRequest(body,automatic);
    }
  }
  catch (error) {
    if (req.body && typeof req.body === 'object') delete req.body.password;
    return reject(res, 400, error.message);
  }
  if (req.body && typeof req.body === 'object') delete req.body.password;

  if (!server) { input.password = ''; return reject(res, 404, 'Сервер не найден.'); }
  if (!server.provisioned_at || !server.wg_public_key || !server.ssh_fingerprint) {
    input.password = '';
    return reject(res, 409, 'Сначала настройте WireGuard на этом VPS через панель.');
  }
  if (server.status !== 'online') { input.password = ''; return reject(res, 409, 'Сервер помечен как недоступный. Включите его перед добавлением устройства.'); }
  if (input.routerLanSubnet) {
    const activeRouterSubnets = db.prepare(`SELECT router_lan_subnet FROM wireguard_peers
      WHERE server_id = ? AND device_type = 'router' AND status IN ('pending', 'active')
        AND router_lan_subnet IS NOT NULL`).all(server.id);
    if (activeRouterSubnets.some((row) => cidrsOverlap(input.routerLanSubnet, row.router_lan_subnet))) {
      input.password = '';
      return reject(res, 409, 'Эта локальная подсеть уже используется другим роутером на данном VPS.');
    }
  }
  const limitKey = `peer:${server.id}:${req.admin.id}`;
  if (!allowOperation(limitKey, 12, 60 * 60 * 1000)) {
    input.password = '';
    return reject(res, 429, 'Слишком много операций с устройствами. Подождите час.');
  }

  let peerId, awgPending;
  let createdOwnerId;
  try {
    const observedFingerprint = automatic ? server.ssh_fingerprint : await probeSshHostKey(server.ssh_host, server.ssh_port || 22);
    if (observedFingerprint !== server.ssh_fingerprint) throw new Error('SSH-отпечаток изменился. Сверьте его с консолью VPS.');
    const awg = input.protocol === 'awg';
    const details = awg ? (automatic ? await issueMobile(server,'info') : await runAwg(server,input.password,'info')) : null;
    const info = awg ? parseAwg(details,db.prepare("SELECT address FROM wireguard_peers WHERE server_id=? AND status IN ('pending','active')").all(server.id).map(r=>r.address)) : null;
    const ownerResult = input.ownerEmail ? resolvePeerOwner(input.ownerName, input.ownerEmail, !input.phone) : null;
    const owner = ownerResult?.user;
    if (ownerResult?.created) createdOwnerId = owner.id;
    const address = info?.address ?? peerAddress(server.id);
    const { privateKey, publicKey: rawPublicKey } = input.phone
      ? {publicKey: phones.nextKey(input.phone.id)} : makeWireGuardClientKeys();
    const publicKey = safePeerKey(rawPublicKey);
    const source = input.phone ? 'iphone' : input.deviceType === 'router' ? 'router' : 'qr';
    const serverAllowedIPs = input.routerLanSubnet ? `${address}/32,${input.routerLanSubnet}` : `${address}/32`;
    const peer = { id: id(), serverId: server.id, name: input.name, deviceType: input.deviceType, address, publicKey, routerLanSubnet: input.routerLanSubnet, status: 'pending', createdAt: nowIso() };
    peerId = peer.id;
    const psk = awg ? crypto.randomBytes(32).toString('base64') : null;
    const location = {country: server.country, code: server.code};
    const profile = awg && !input.phone ? awgProfile(info,server.ssh_host,privateKey,publicKey,psk,input.deviceType==='mobile',location) : null;
    const claim = source === 'qr' && !awg ? crypto.randomBytes(32).toString('base64url') : null;
    const config = input.phone ? null : profile?.config ?? [
      '[Interface]',
      `PrivateKey = ${privateKey}`,
      `Address = ${address}/32`,
      'DNS = 1.1.1.1',
      ...(input.deviceType === 'router' ? ['MTU = 1280'] : []),
      '',
      '[Peer]',
      `PublicKey = ${server.wg_public_key}`,
      `Endpoint = ${server.endpoint}`,
      input.deviceType === 'router' ? 'AllowedIPs = 0.0.0.0/0' : 'AllowedIPs = 0.0.0.0/0, ::/0',
      'PersistentKeepalive = 25',
      ...(claim ? [`# NEOS-QR: ${claim}`, `# NEOS-SERVER: ${JSON.stringify(location)}`] : []),
      '',
    ].join('\n');
    const qrDataUrl = !input.phone && input.deviceType === 'mobile'
      ? await QRCode.toDataURL(profile?.qr ?? config, {
          errorCorrectionLevel: 'M', margin: awg ? 4 : 2, width: awg ? 720 : 360,
          color: { dark: '#11131a', light: '#ffffff' },
        })
      : null;
    db.prepare(`INSERT INTO wireguard_peers(id, server_id, name, device_type, address, public_key, status, created_at, user_id, source, router_lan_subnet, protocol)
      VALUES (?, ?, ?, ?, ?, ?, 'pending', ?, ?, ?, ?, ?)`).run(peer.id, peer.serverId, peer.name, peer.deviceType, peer.address, peer.publicKey, peer.createdAt, owner?.id ?? null, source, peer.routerLanSubnet, input.protocol);
    if (claim) phones.issueQr(peer.id, claim);

    if (input.phone) phones.assign(peer,input.phone,server,awg ? {
      hostName:server.ssh_host, port:info.port, server_pub_key:info.server,
      client_ip:address, psk_key:psk, ...info.fields,
    } : null);
    const marker = `# NEOS-PEER ${publicKey}`;
    const script = `set -Eeuo pipefail
CONFIG=/etc/wireguard/neos0.conf
IFACE=neos0
PUBLIC_KEY='${publicKey}'
SERVER_ALLOWED_IPS='${serverAllowedIPs}'
ROUTER_LAN_SUBNET='${input.routerLanSubnet || ''}'
MARKER='${marker}'
test -r "$CONFIG" || { echo 'Файл конфигурации WireGuard не найден.' >&2; exit 31; }
wg show "$IFACE" >/dev/null 2>&1 || { echo 'Интерфейс neos0 не запущен.' >&2; exit 32; }
if wg show "$IFACE" peers | grep -Fxq "$PUBLIC_KEY" || grep -Fq "$MARKER" "$CONFIG"; then echo 'Такое устройство уже существует на сервере.' >&2; exit 33; fi
printf '\\n%s\\n[Peer]\\nPublicKey = %s\\nAllowedIPs = %s\\n' "$MARKER" "$PUBLIC_KEY" "$SERVER_ALLOWED_IPS" >> "$CONFIG"
rollback_peer_config() {
  TEMP_CONFIG="$(mktemp)"
  awk -v marker="$MARKER" '$0 == marker { skip = 3; next } skip > 0 { skip--; next } { print }' "$CONFIG" > "$TEMP_CONFIG"
  cat "$TEMP_CONFIG" > "$CONFIG"
  rm -f "$TEMP_CONFIG"
}
if ! wg set "$IFACE" peer "$PUBLIC_KEY" allowed-ips "$SERVER_ALLOWED_IPS"; then
  rollback_peer_config
  exit 34
fi
if [ -n "$ROUTER_LAN_SUBNET" ] && ! ip route replace "$ROUTER_LAN_SUBNET" dev "$IFACE"; then
  wg set "$IFACE" peer "$PUBLIC_KEY" remove
  rollback_peer_config
  exit 36
fi
echo NEOS_PEER_CREATED`;
    if (automatic) {
      if (awg) await issueMobile(server,'add',{pub:publicKey,psk,addr:address,expected:info.server,port:info.port});
      else await issueMobile(server,'wg',{pub:publicKey,addr:address,lan:input.routerLanSubnet});
    } else if (awg) {
      awgPending=publicKey;
      await runAwg(server,input.password,'add',{pub:publicKey,psk,addr:address,expected:info.server,port:info.port});
    } else await runWireGuardAdminCommand(server, input.password, script);
    const activatePeer = db.transaction(() => {
      db.prepare("UPDATE wireguard_peers SET status = 'active' WHERE id = ?").run(peer.id);
      if (owner) recalculateUserDevices(owner.id);
    });
    activatePeer();
    awgPending=null;
    res.set('Cache-Control','no-store');
    addActivity(input.phone ? 'Отправлен профиль на iPhone' : awg ? 'Добавлено устройство AmneziaWG' : peer.deviceType === 'router' ? 'Добавлен роутер Keenetic (WireGuard)' : 'Добавлено QR-устройство WireGuard', `${peer.name} · ${owner?.email ?? 'ожидает сканирования'} · ${server.name}`);
    return res.status(201).json({ data: {
      peer: { id: peer.id, protocol: input.protocol, serverId: peer.serverId, name: peer.name, deviceType: peer.deviceType, address: peer.address, routerLanSubnet: peer.routerLanSubnet, status: 'active', source, createdAt: peer.createdAt, userName: owner?.name ?? null, userEmail: owner?.email ?? null, userState: owner?.state ?? null },
      config,
      qrDataUrl,
      privateKeyDelivery: input.phone ? 'on_device' : 'shown_once',
    } });
  } catch (error) {
    if (awgPending) {
      try { await runAwg(server,input.password,'remove',{pub:awgPending}); }
      catch { return reject(res,502,'Проверьте незавершённую запись AWG в устройствах. Если доступ не выдан, отзовите её.'); }
    }
    if (peerId) db.prepare('DELETE FROM wireguard_peers WHERE id = ? AND status = \'pending\'').run(peerId);
    if (createdOwnerId) db.prepare("DELETE FROM users WHERE id = ? AND state = 'pending' AND password_hash IS NULL AND NOT EXISTS (SELECT 1 FROM wireguard_peers WHERE user_id = users.id) AND NOT EXISTS (SELECT 1 FROM phones WHERE email = users.email AND token_hash IS NOT NULL)").run(createdOwnerId);
    console.error('WireGuard peer creation failed:', String(error?.message || error).slice(0, 500));
    return reject(res, 502, `Не удалось добавить устройство: ${String(error?.message || 'ошибка SSH').slice(0, 1200)}`);
  } finally {
    input.password = '';
  }
});

app.delete('/api/admin/servers/:id/peers/:peerId', requireAdmin, async (req, res) => {
  const server = db.prepare('SELECT * FROM servers WHERE id = ?').get(req.params.id);
  if (!server) return reject(res, 404, 'Сервер не найден.');
  const peer = db.prepare('SELECT * FROM wireguard_peers WHERE id = ? AND server_id = ?').get(req.params.peerId, server.id);
  if (!peer) return reject(res, 404, 'Устройство не найдено.');
  if (peer.status === 'revoked') return res.json({ data: { revoked: true } });
  const password = managedMobile(server) ? null : req.body?.password;
  if (!managedMobile(server) && (typeof password !== 'string' || password.length < 1 || password.length > 200 || /[\r\n\0]/.test(password))) {
    if (req.body && typeof req.body === 'object') delete req.body.password;
    return reject(res, 400, 'Введите SSH-пароль сервера. Пароль нужен только для этой операции.');
  }
  if (req.body && typeof req.body === 'object') delete req.body.password;
  const limitKey = `peer:${server.id}:${req.admin.id}`;
  if (!allowOperation(limitKey, 12, 60 * 60 * 1000)) return reject(res, 429, 'Слишком много операций с устройствами. Подождите час.');
  try {
    const observedFingerprint = managedMobile(server) ? server.ssh_fingerprint : await probeSshHostKey(server.ssh_host, server.ssh_port || 22);
    if (observedFingerprint !== server.ssh_fingerprint) throw new Error('SSH-отпечаток изменился. Сверьте его с консолью VPS.');
    const publicKey = safePeerKey(peer.public_key);
    const marker = `# NEOS-PEER ${publicKey}`;
    const script = `set -Eeuo pipefail
CONFIG=/etc/wireguard/neos0.conf
IFACE=neos0
PUBLIC_KEY='${publicKey}'
ROUTER_LAN_SUBNET='${peer.router_lan_subnet || ''}'
MARKER='${marker}'
test -r "$CONFIG" || { echo 'Файл конфигурации WireGuard не найден.' >&2; exit 31; }
grep -Fq "$MARKER" "$CONFIG" || { echo 'Постоянная запись устройства не найдена в конфигурации.' >&2; exit 35; }
if wg show "$IFACE" >/dev/null 2>&1; then wg set "$IFACE" peer "$PUBLIC_KEY" remove; fi
TEMP_CONFIG="$(mktemp)"
awk -v marker="$MARKER" '$0 == marker { skip = 3; next } skip > 0 { skip--; next } { print }' "$CONFIG" > "$TEMP_CONFIG"
cat "$TEMP_CONFIG" > "$CONFIG"
rm -f "$TEMP_CONFIG"
if [ -n "$ROUTER_LAN_SUBNET" ] && ! grep -Fq "$ROUTER_LAN_SUBNET" "$CONFIG"; then
  ip route del "$ROUTER_LAN_SUBNET" dev "$IFACE" 2>/dev/null || true
fi
echo NEOS_PEER_REVOKED`;
    if (managedMobile(server)) {
      await issueMobile(server,peer.protocol==='awg'?'awg-remove':'wg-remove',
        {pub:publicKey,addr:peer.address,lan:peer.router_lan_subnet});
    } else if(peer.protocol==='awg') await runAwg(server,password,'remove',{pub:publicKey});
    else await runWireGuardAdminCommand(server, password, script);
    db.transaction(() => {
      db.prepare("UPDATE wireguard_peers SET status = 'revoked', revoked_at = ? WHERE id = ?").run(nowIso(), peer.id);
      recalculateUserDevices(peer.user_id);
    })();
    addActivity(peer.protocol==='awg' ? 'Отозвано устройство AmneziaWG' : 'Отозвано устройство WireGuard', `${peer.name} · ${server.name}`);
    return res.json({ data: { revoked: true } });
  } catch (error) {
    console.error('WireGuard peer revocation failed:', String(error?.message || error).slice(0, 500));
    return reject(res, 502, `Не удалось отозвать устройство: ${String(error?.message || 'ошибка SSH').slice(0, 1200)}`);
  } finally {
    if (req.body && typeof req.body === 'object') delete req.body.password;
  }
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
  const duplicate = db.prepare('SELECT id FROM servers WHERE ssh_host = ?').get(input.host);
  if (duplicate) {
    input.password = '';
    return reject(res, 409, 'Этот VPS уже есть в реестре. Установка отменена.');
  }

  try {
    const observedFingerprint = await probeSshHostKey(input.host, input.sshPort);
    if (observedFingerprint !== input.fingerprint) return reject(res, 409, 'SSH-отпечаток изменился после проверки. Проверьте сервер и повторите шаг.');
    const serverId = id();
    const pair=sshUtils.generateKeyPairSync('ed25519');
    const controlPublic=pair.public.trim().split(/\s+/).slice(0,2).join(' ');
    if(!/^ssh-ed25519 [A-Za-z0-9+/]{68}$/.test(controlPublic))throw Error('Ошибка ключа управления.');
    fs.writeFileSync(controlPath(serverId),pair.private,{mode:0o600,flag:'wx'});
    let result;
    try {
      result=await provisionVpn({...input,serverId,controlPublic});
    } catch(error) {
      if(error.message.startsWith('Настройка остановлена:'))fs.unlinkSync(controlPath(serverId));
      throw error;
    }
    const timestamp = nowIso();
    const endpoint = `${input.host}:${result.port}`;
    db.prepare(`INSERT INTO servers(
      id, name, country, code, endpoint, status, load, ping,
      ssh_host, ssh_port, ssh_user, ssh_fingerprint, wg_interface, wg_public_key, wg_port, awg_port, provisioned_at,
      created_at, updated_at
    ) VALUES (?, ?, ?, ?, ?, 'online', 0, NULL, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`)
      .run(serverId, input.name, input.country, input.code, endpoint, input.host, input.sshPort,
        input.username, input.fingerprint, result.interface, result.publicKey, result.port, result.awgPort || null, timestamp, timestamp, timestamp);
    addActivity(result.awgPort ? 'Настроены WireGuard и AmneziaWG' : 'Настроен WireGuard-узел', `${input.name} · ${input.country}`);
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
    const next = { ...old, ...patch, code: (patch.code || old.code).toUpperCase(), updated_at: nowIso() };
    db.prepare(`UPDATE servers SET name = ?, country = ?, code = ?, endpoint = ?, status = ?, load = ?, ping = ?, updated_at = ? WHERE id = ?`)
      .run(next.name, next.country, next.code, next.endpoint, next.status, next.load, next.ping, next.updated_at, old.id);
    addActivity('Обновлён узел', next.name);
    res.json({ data: mapServer(db.prepare('SELECT * FROM servers WHERE id = ?').get(old.id)) });
  } catch (error) {
    reject(res, 400, error.message);
  }
});

app.post('/api/admin/servers/:id/retire', requireAdmin, (req,res)=>{
  const id=req.params.id;
  if(req.body?.action!=='retire')return reject(res,400,'Подтвердите удаление узла.');
  try {
    const data=retireServer(db,id,req.body.confirm,controlPath(id));
    res.json({data});
  } catch {
    return reject(res,409,'Не удалось удалить узел. Проверьте адрес и обновите список.');
  }
});

app.delete('/api/admin/servers/:id', requireAdmin, (req, res) => {
  const server = db.prepare('SELECT id, name FROM servers WHERE id = ?').get(req.params.id);
  if (!server) return reject(res, 404, 'Сервер не найден.');
  const activePeers = Number(db.prepare("SELECT COUNT(*) AS count FROM wireguard_peers WHERE server_id = ? AND status IN ('pending', 'active')").get(server.id).count);
  if (activePeers > 0) return reject(res, 409, 'Сначала отзовите все активные устройства на этом сервере.');
  db.prepare('DELETE FROM servers WHERE id = ?').run(server.id);
  const file=controlPath(server.id);
  if(file && fs.existsSync(file))fs.unlinkSync(file);
  addActivity('Удалён узел из реестра', server.name);
  res.json({ data: { deleted: true } });
});

app.post('/api/admin/users', requireAdmin, (req, res) => {
  let input;
  try { input = parsePeerOwner(req.body || {}); }
  catch (error) { return reject(res, 400, error.message); }
  if (db.prepare('SELECT 1 FROM users WHERE email = ?').get(input.ownerEmail)) {
    return reject(res, 409, 'Пользователь с такой почтой уже есть в списке.');
  }
  const {user} = resolvePeerOwner(input.ownerName, input.ownerEmail, false);
  return res.status(201).json({data:{id:user.id, name:user.name, email:user.email}});
});

// Share each short-lived snapshot between administrators. Only collect public
// handshake times and byte counts from the pinned local VPN service.
let polling;
let snapshot;
async function directorySnapshot() {
  if (polling) return polling;
  if (snapshot && Date.now()-snapshot.at < 6500) return snapshot;
  polling = (async()=>{
    const states = new Map(), samples=new Map();
    const servers = db.prepare("SELECT * FROM servers WHERE provisioned_at IS NOT NULL").all().filter(managedMobile);
    const update = db.prepare("UPDATE wireguard_peers SET last_handshake_at=COALESCE(?,last_handshake_at),bytes_received=?,bytes_sent=? WHERE id=? AND status='active' AND public_key=?");
    const save = db.transaction((rows,status)=>{
      for (const row of rows) {
        const key=row.public_key;
        if(!status.handshakes.has(key)) continue;
        const stamp=status.handshakes.get(key);
        const last=stamp>0?new Date(stamp*1000).toISOString():null;
        const bytes=status.transfers.get(key);
        if(bytes)samples.set(row.id,{...bytes,at:Date.now()});
        update.run(last,bytes?.received||0,bytes?.sent||0,row.id,key);
        states.set(row.id,peerConnectionState(last));
      }
    });
    await Promise.all(servers.map(async server=>{
      const peers=db.prepare("SELECT id,protocol,public_key FROM wireguard_peers WHERE server_id=? AND status='active'").all(server.id);
      await Promise.all(['wg','awg'].map(async protocol=>{
        const rows=peers.filter(p=>(p.protocol||'wg')===protocol);
        if(!rows.length)return;
        try {
          const output=await issueMobile(server,protocol+'-status');
          save(rows,readWireGuardPeerStatus(output));
        } catch { /* Missing protocol data stays unknown, never assumed offline. */ }
      }));
    }));
    snapshot={states,samples,at:Date.now()};
    return snapshot;
  })();
  try {return await polling;} finally {polling=null;}
}

function ownedProfiles(uid){
  return db.prepare('SELECT * FROM wireguard_peers WHERE user_id=? ORDER BY id').all(uid);
}
function removeUserRecords(user){
  db.transaction(()=>{
    if(ownedProfiles(user.id).some(p=>p.status!=='revoked'))throw Error('Появился новый профиль. Обновите список.');
    if(db.prepare(`SELECT 1 FROM phone_profiles f JOIN phone_keys k ON k.pub=f.pub
      JOIN phones p ON p.id=k.phone JOIN wireguard_peers w ON w.id=f.peer
      WHERE p.email=? AND w.user_id IS NOT ?`).get(user.email,user.id))
      throw Error('К телефону привязан профиль другого владельца. Сначала проверьте привязки.');
    db.prepare('DELETE FROM phone_qr_claims WHERE account=? OR peer IN (SELECT id FROM wireguard_peers WHERE user_id=?)').run(user.id,user.id);
    db.prepare('DELETE FROM wireguard_peers WHERE user_id=?').run(user.id);
    db.prepare('DELETE FROM phones WHERE email=?').run(user.email);
    db.prepare('DELETE FROM user_sessions WHERE user_id=?').run(user.id);
    db.prepare('DELETE FROM subscriptions WHERE user_id=?').run(user.id);
    db.prepare('DELETE FROM users WHERE id=?').run(user.id);
    addActivity('Пользователь удалён','Профили и привязки удалены');
  })();
}
function standaloneProfiles(id,owner=null){
  return db.prepare('SELECT * FROM wireguard_peers WHERE id=? AND user_id IS ?').all(id,owner);
}
async function manageUser(req,res){
  const single=!!req.params.peer;
  const read=()=>single?standaloneProfiles(req.params.peer,req.params.id):ownedProfiles(req.params.id);
  const user=single?{id:req.params.id||"peer:"+req.params.peer}:db.prepare('SELECT id,email FROM users WHERE id=?').get(req.params.id);
  if(!user)return reject(res,404,'Пользователь не найден.');
  const deleting=req.method==='DELETE';
  const profiles=read();
  if(single&&!profiles.length)return reject(res,409,'Профиль удалён или уже назначен пользователю.');
  const active=profiles.filter(p=>p.status==='active');
  if(changingUsers.has(user.id)||profiles.some(p=>p.status==='pending')||
     req.body?.confirm!==(deleting?'delete':'revoke')||
     !Array.isArray(req.body?.profiles)||JSON.stringify(req.body.profiles.slice().sort())!==JSON.stringify(active.map(p=>p.id).sort()))
    return reject(res,409,'Список профилей изменился или операция уже выполняется. Обновите список.');
  const jobs=active.map(peer=>({peer,server:db.prepare('SELECT * FROM servers WHERE id=?').get(peer.server_id)}));
  if(jobs.some(j=>!managedMobile(j.server)))return reject(res,409,'Для одного из серверов нет автоматического управления. Сначала отзовите его профили в разделе серверов.');
  changingUsers.add(user.id);
  let count=0;
  try {
    for(const {peer,server} of jobs){
      if(!read().some(p=>p.id===peer.id&&p.status==='active'))throw Error('Список профилей изменился.');
      await issueMobile(server,peer.protocol==='awg'?'awg-remove':'wg-remove',
        {pub:safePeerKey(peer.public_key),addr:peer.address,lan:peer.router_lan_subnet});
      db.transaction(()=>{
        db.prepare("UPDATE wireguard_peers SET status='revoked',revoked_at=? WHERE id=?").run(nowIso(),peer.id);
        const owner=db.prepare('SELECT user_id FROM wireguard_peers WHERE id=?').get(peer.id);
        if(owner?.user_id)recalculateUserDevices(owner.user_id);
      })();
      count++;
    }
    if(read().some(p=>p.status!=='revoked'))throw Error('Появился новый профиль.');
    if(single&&deleting){
      db.transaction(()=>{
        const removed=db.prepare("DELETE FROM wireguard_peers WHERE id=? AND user_id IS ? AND status='revoked'").run(req.params.peer,req.params.id??null);
        if(!removed.changes)throw Error('Профиль уже изменился. Обновите список.');
        recalculateUserDevices(req.params.id);
        addActivity('Удалён профиль VPN','Профиль удалён');
      })();
    }else if(deleting)removeUserRecords(user);
    else addActivity('Отозван доступ VPN','Отозвано профилей — '+count);
    res.json({data:{deleted:deleting,revoked:count}});
  }catch(error){
    const reason=error.code ? 'Ошибка сохранения данных.' : error.message;
    return reject(res,502,'Запись сохранена. Отозвано '+count+' из '+active.length+'. '+reason);
  }finally{changingUsers.delete(user.id);}
}
app.post('/api/admin/users/:id/revoke',requireAdmin,manageUser);
app.delete('/api/admin/users/:id',requireAdmin,manageUser);

app.post('/api/admin/unassigned/:peer/revoke',requireAdmin,manageUser);
app.delete('/api/admin/unassigned/:peer',requireAdmin,manageUser);
app.post('/api/admin/users/:id/profiles/:peer/revoke',requireAdmin,manageUser);
app.delete('/api/admin/users/:id/profiles/:peer',requireAdmin,manageUser);
app.get(['/api/admin/users/:id/profiles/:peer/connection','/api/admin/users/:id/connection','/api/admin/unassigned/:peer/connection'],requireAdmin,async(req,res)=>{
  res.set('Cache-Control','no-store');
  const live=await directorySnapshot();
  if(!req.params.peer&&!db.prepare('SELECT 1 FROM users WHERE id=?').get(req.params.id))return reject(res,404,'Пользователь удалён.');
  const entries=req.params.peer?standaloneProfiles(req.params.peer,req.params.id):ownedProfiles(req.params.id);
  if(req.params.peer&&!entries.length)return reject(res,404,'Профиль больше не доступен.');
  const profiles=entries.filter(p=>p.status==='active').map(p=>({
    id:p.id,state:live.states.get(p.id)||'unknown',sample:live.samples.get(p.id)||null
  }));
  res.json({data:{profiles,checkedAt:live.at}});
});

app.get('/api/admin/users', requireAdmin, async (req, res) => {
  const live=req.query.include==='unassigned' ? await directorySnapshot() : null;
  res.set('Cache-Control','no-store');
  const rows = db.prepare(`SELECT users.id, users.name, users.email, users.plan, users.devices, users.state, users.created_at, users.updated_at,
      (SELECT COUNT(*) FROM wireguard_peers WHERE wireguard_peers.user_id = users.id AND wireguard_peers.source = 'qr') AS qr_profiles,
      (SELECT COUNT(*) FROM wireguard_peers WHERE wireguard_peers.user_id = users.id AND wireguard_peers.status = 'active') AS active_devices,
      (SELECT MAX(last_handshake_at) FROM wireguard_peers WHERE wireguard_peers.user_id = users.id AND wireguard_peers.status = 'active') AS last_handshake_at
    FROM users ORDER BY users.created_at DESC`).all().map(mapUser);
  const users = phones.withPhones(rows);
  if (req.query.include !== 'unassigned') return res.json({data: users});
  const profiles = db.prepare(`SELECT w.id,w.user_id,w.name,w.server_id,s.name AS server_name,
      w.protocol,w.device_type,w.source,w.address,w.status,w.created_at,w.last_handshake_at,
      p.received AS phone_received, p.peer IS NOT NULL AS phone_assigned,
      EXISTS(SELECT 1 FROM phone_revocations q WHERE q.peer=w.id) AS revocation_queued,
      c.peer IS NOT NULL AND c.scanned_at IS NULL AS can_claim
    FROM wireguard_peers w LEFT JOIN servers s ON s.id=w.server_id
    LEFT JOIN phone_qr_claims c ON c.peer=w.id
    LEFT JOIN phone_profiles p ON p.peer=w.id
    ORDER BY w.created_at DESC`).all();
  const owners = new Map(users.map(user => [user.id,user]));
  const unassigned = [];
  for (const user of users) user.profiles = [];
  for (const peer of profiles) {
    peer.connection_state=peer.status==='active' ? live.states.get(peer.id) || 'unknown' : 'no_device';
    if(peer.connection_state==='never' && peer.last_handshake_at) peer.connection_state='previous';
    const owner = owners.get(peer.user_id);
    if (owner) owner.profiles.push(peer);
    else unassigned.push(peer);
  }
  for(const user of users){
    const labels=user.profiles.map(p=>p.connection_state);
    user.connection_state=['recent','unknown','previous','never'].find(x=>labels.includes(x))||'no_device';
  }
  res.json({data: {users,unassigned,checkedAt:live.at,unknown:profiles.filter(p=>p.connection_state==='unknown').length}});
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
  const activePeers = Number(db.prepare("SELECT COUNT(*) AS count FROM wireguard_peers WHERE status = 'active'").get().count);
  res.json({ data: {
    connected: false,
    configuredServers: configured,
    message: configured
      ? `WireGuard установлен на ${configured} узле. Активных устройств: ${activePeers}.`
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
