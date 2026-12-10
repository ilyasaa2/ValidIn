const express = require('express');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const app = express();
app.use(express.json({ limit: '8mb' }));

const asyncHandler = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

// CORS & Security Headers middleware for Vercel / Mobile Flutter / Browser clients
app.use((req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'SAMEORIGIN');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
  res.setHeader(
    'Access-Control-Allow-Headers',
    'Authorization, Content-Type, Accept, Origin, X-Requested-With, X-Client-Type, X-Client-Ref, Idempotency-Key'
  );
  res.setHeader('Access-Control-Expose-Headers', 'Retry-After');
  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  next();
});

const os = require('os');
const TMP_DIR = fs.existsSync('/tmp') ? '/tmp' : os.tmpdir();
const TMP_STORE_PATH = path.join(TMP_DIR, 'validin_vercel_store_v2.json');
const LEGACY_TMP_PATH = path.join(TMP_DIR, 'validin_vercel_docs_v1.json');
const AUTH_SECRET = process.env.VALIDIN_AUTH_SECRET || 'validin-untidar-ft-2026-hmac-secret';
if (process.env.VERCEL && !process.env.VALIDIN_AUTH_SECRET) {
  console.warn('[SECURITY] VALIDIN_AUTH_SECRET belum diset di environment Vercel; menggunakan fallback dev secret.');
}
const TOKEN_TTL_MS = 7 * 24 * 60 * 60 * 1000;
const MAX_PDF_BYTES = 5 * 1024 * 1024;
const LOGIN_WINDOW_MS = 60 * 1000;
const LOGIN_MAX_FAILURES = 5;
const loginFailures = new Map();

function getKvConfig() {
  const url = process.env.KV_REST_API_URL || process.env.UPSTASH_REDIS_REST_URL;
  const token = process.env.KV_REST_API_TOKEN || process.env.UPSTASH_REDIS_REST_TOKEN;
  if (url && token) {
    return { url: url.replace(/\/$/, ''), token };
  }
  return null;
}

function getRedisUrl() {
  return String(
    process.env.REDIS_URL ||
    process.env.STORAGE_REDIS_URL ||
    process.env.KV_URL ||
    ''
  ).trim();
}

function hasRemoteKv() {
  return Boolean(getKvConfig() || getRedisUrl());
}

let redisClient = null;
function getRedisClient() {
  const url = getRedisUrl();
  if (!url) return null;
  if (redisClient) return redisClient;
  const Redis = require('ioredis');
  redisClient = new Redis(url, {
    maxRetriesPerRequest: 2,
    connectTimeout: 5000,
    enableReadyCheck: false
  });
  redisClient.on('error', () => {});
  return redisClient;
}

function hashPassword(password, salt = 'validin_ft_2026') {
  return crypto.scryptSync(String(password), salt, 32).toString('hex');
}

function verifyPassword(password, storedHash, salt = 'validin_ft_2026') {
  const actual = Buffer.from(hashPassword(password, salt), 'hex');
  const expected = Buffer.from(String(storedHash || ''), 'hex');
  if (actual.length !== expected.length) return false;
  return crypto.timingSafeEqual(actual, expected);
}

function stripSensitiveUser(user) {
  const { passwordHash, salt, ...safe } = user;
  return safe;
}

const DEFAULT_USERS = [
  {
    id: 'usr-1',
    role: 'sekretaris',
    name: 'Hanif Abdillah Alatas',
    idNum: '2420506041',
    title: 'Sekretaris Panitia DigitalWave 2026',
    dept: 'Panitia DigitalWave FT UNTIDAR',
    dutyDesc: 'Membuat dan mengunggah surat permohonan resmi.',
    email: 'hanif.abdillah@students.untidar.ac.id',
    salt: 'validin_seed_1',
    passwordHash: hashPassword(process.env.VALIDIN_PIN_SEKRETARIS || '123456', 'validin_seed_1')
  },
  {
    id: 'usr-2',
    role: 'ketua_pelaksana',
    name: 'Emannuel Henji Pratama Putra',
    idNum: '2505060012',
    title: 'Ketua Panitia Pelaksana',
    dept: 'Panitia DigitalWave FT UNTIDAR',
    dutyDesc: 'Menandatangani pertanggungjawaban teknis kegiatan.',
    email: 'emannuel.henji@students.untidar.ac.id',
    salt: 'validin_seed_2',
    passwordHash: hashPassword(process.env.VALIDIN_PIN_PELAKSANA || '123456', 'validin_seed_2')
  },
  {
    id: 'usr-3',
    role: 'ketua_himatif',
    name: 'Naufal Miftakhul Siddiq',
    idNum: '2440506060',
    title: 'Ketua Umum HIMATIF UNTIDAR',
    dept: 'Himpunan Mahasiswa Teknologi Informasi',
    dutyDesc: 'Memberikan paraf persetujuan perwakilan ormawa.',
    email: 'naufal.miftakhul@students.untidar.ac.id',
    salt: 'validin_seed_3',
    passwordHash: hashPassword(process.env.VALIDIN_PIN_KETUA || '244050', 'validin_seed_3')
  },
  {
    id: 'usr-4',
    role: 'wadek',
    name: 'Dr. Sigit Iswahyudi, S.T., M.T.',
    idNum: '197510302021211005',
    title: 'Wakil Dekan Bidang Akademik & Kemahasiswaan FT UNTIDAR',
    dept: 'Dekanat Fakultas Teknik UNTIDAR',
    dutyDesc: 'Memberikan disposisi dan pengesahan resmi QR Code surat.',
    email: 'sigit.iswahyudi@untidar.ac.id',
    salt: 'validin_seed_4',
    passwordHash: hashPassword(process.env.VALIDIN_PIN_WADEK || '197510', 'validin_seed_4')
  },
  {
    id: 'usr-5',
    role: 'satpam',
    name: 'Sutrisno',
    idNum: 'SAT-UNTIDAR-09',
    title: 'Petugas Keamanan Kampus FT UNTIDAR',
    dept: 'Pos Jaga Keamanan FT UNTIDAR',
    dutyDesc: 'Memeriksa keabsahan izin QR dan membuka akses gedung kuliah.',
    email: 'keamanan.ft@untidar.ac.id',
    salt: 'validin_seed_5',
    passwordHash: hashPassword(process.env.VALIDIN_PIN_SATPAM || '000009', 'validin_seed_5')
  },
  {
    id: 'usr-admin',
    role: 'admin',
    name: 'Administrator ValidIn FT',
    idNum: 'ADMIN01',
    title: 'Administrator Sistem Persuratan FT UNTIDAR',
    dept: 'Subbagian Kemahasiswaan & Akademik FT',
    dutyDesc: 'Mendaftarkan, memverifikasi, dan mengelola seluruh akun resmi ValidIn.',
    email: 'admin@untidar.ac.id',
    salt: 'validin_seed_admin',
    passwordHash: hashPassword(process.env.VALIDIN_PIN_ADMIN || '123456', 'validin_seed_admin')
  }
];

function ensureDefaultUsers(users) {
  const list = Array.isArray(users) ? [...users] : [];
  for (const seed of DEFAULT_USERS) {
    const exists = list.some(
      (u) =>
        u.id === seed.id ||
        String(u.idNum || '').toLowerCase() === String(seed.idNum).toLowerCase()
    );
    if (!exists) {
      list.push(JSON.parse(JSON.stringify(seed)));
    }
  }
  return list;
}

const DEFAULT_DOCS = [
  {
    id: 'DOC-UNTIDAR-026A',
    regNumber: '026.a/E/PM/HIMATIF/UNTIDAR/IX/2026',
    title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
    type: 'Peminjaman Tempat / Gedung',
    eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
    organization: 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    borrowedItems: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    eventDate: 'Minggu dan Sabtu, 27 September dan 3 Oktober 2026',
    eventTime: '06.00 - 16.00 WIB',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    contactPerson: '6285184709553',
    attachmentName: 'surat_permohonan_digitalwave_2026.pdf',
    attachmentSizeBytes: 1468006,
    hasAttachmentFile: false,
    status: 'disetujui',
    createdAt: '9 September 2026',
    qrToken: '7e4b2d19-8663-4871-9f93-c4083a48e89f',
    hashVersion: 2,
    hashSha256: 'f5242c77543debf4aef67b98fffd9077181c0b8970994984ad504be7fd0486c6',
    dispositionNote:
      'ACC dt 23/9/26: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.',
    revisionNotes: '',
    secretaryApproval: { by: 'Hanif Abdillah Alatas', npm: '2420506041', at: '9 September 2026' },
    pelaksanaApproval: { by: 'Emannuel Henji Pratama Putra', npm: '2505060012', at: '9 September 2026' },
    ketuaApproval: { by: 'Naufal Miftakhul Siddiq', npm: '2440506060', role: 'Ketua HIMATIF UNTIDAR', at: '10 September 2026' },
    pembinaApproval: {
      by: 'Dr. Sigit Iswahyudi, S.T., M.T.',
      nip: '197510302021211005',
      role: 'Wakil Dekan Bidang Akademik dan Kemahasiswaan Fakultas Teknik',
      at: '23 September 2026'
    }
  },
  {
    id: 'DOC-UNTIDAR-026B',
    regNumber: '026.b/E/PM/HIMATIF/UNTIDAR/IX/2026',
    title: 'Surat Permohonan Peminjaman Sound dan 2 Buah Mikrofon',
    type: 'Peminjaman Fasilitas / Alat',
    eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
    organization: 'HIMATIF Fakultas Teknik UNTIDAR',
    destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    borrowedItems: 'Sound system dan 2 buah mikrofon kabel',
    eventDate: 'Sabtu, 24 Oktober 2026',
    eventTime: '08.00 - 15.00 WIB',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    contactPerson: '6285184709553',
    attachmentName: 'surat_peminjaman_sound_ft.pdf',
    attachmentSizeBytes: 942080,
    hasAttachmentFile: false,
    status: 'menunggu_pembina',
    createdAt: '18 September 2026',
    qrToken: '3c71a99b-f722-4882-a901-b208941bc391',
    hashSha256: 'a12bc4439df68903e1074a9840291dfce847291048201fa849204bca091834ef',
    dispositionNote: '',
    revisionNotes: '',
    secretaryApproval: { by: 'Hanif Abdillah Alatas', npm: '2420506041', at: '18 September 2026' },
    pelaksanaApproval: { by: 'Emannuel Henji Pratama Putra', npm: '2505060012', at: '18 September 2026' },
    ketuaApproval: { by: 'Naufal Miftakhul Siddiq', npm: '2440506060', role: 'Ketua HIMATIF UNTIDAR', at: '19 September 2026' },
    pembinaApproval: null
  }
];

const DEFAULT_LOGS = [
  {
    docId: 'DOC-UNTIDAR-026A',
    title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
    room: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    scannedAt: new Date(Date.now() - 2 * 3600 * 1000).toISOString(),
    isApproved: true,
    officerName: 'Sutrisno (Satpam FT)',
    actionTaken: 'Kunci Ruang Kelas Diserahkan'
  }
];

let memoryStore = null;

function normalizeDocumentSchema(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return raw;
  const copy = { ...raw };
  const resolvedClientRef = copy.clientRef ?? copy.client_ref ?? null;
  delete copy.client_ref;
  delete copy.submitterRole;
  const normalizedStatus = copy.status === 'perlu_revisi' ? 'revisi' : (copy.status || 'menunggu_sekretaris');
  return {
    id: String(copy.id || ''),
    clientRef: resolvedClientRef ? String(resolvedClientRef) : null,
    regNumber: String(copy.regNumber || '-'),
    title: String(copy.title || 'Surat Permohonan'),
    type: String(copy.type || 'Peminjaman Fasilitas / Alat'),
    eventName: String(copy.eventName || ''),
    organization: String(copy.organization || 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)'),
    destination: String(copy.destination || 'Yth. Dekan Fakultas Teknik di Universitas Tidar'),
    location: String(copy.location || ''),
    borrowedItems: String(copy.borrowedItems || copy.location || ''),
    eventDate: String(copy.eventDate || ''),
    eventTime: String(copy.eventTime || ''),
    submitterName: String(copy.submitterName || ''),
    submitterNim: String(copy.submitterNim || ''),
    secretaryName: String(copy.secretaryName || ''),
    secretaryNim: String(copy.secretaryNim || ''),
    ketuaName: copy.ketuaName || 'Naufal Miftakhul Siddiq',
    ketuaNim: copy.ketuaNim || '2440506060',
    pembinaName: copy.pembinaName || 'Dr. Sigit Iswahyudi, S.T., M.T.',
    pembinaNip: copy.pembinaNip || '197510302021211005',
    participantName: String(copy.participantName || ''),
    participantNim: String(copy.participantNim || ''),
    contactPerson: String(copy.contactPerson || ''),
    contactName: String(copy.contactName || ''),
    requiresKetua: copy.requiresKetua !== false,
    requiresPembina: copy.requiresPembina !== false,
    attachmentName: String(copy.attachmentName || ''),
    attachmentSizeBytes: copy.attachmentSizeBytes ?? null,
    hasAttachmentFile: Boolean(copy.hasAttachmentFile),
    ownerId: copy.ownerId || null,
    createdById: copy.createdById || null,
    createdByName: copy.createdByName ? String(copy.createdByName) : '',
    createdByRole: copy.createdByRole ? String(copy.createdByRole) : '',
    status: normalizedStatus,
    createdAt: String(copy.createdAt || ''),
    createdAtIso: copy.createdAtIso || null,
    qrToken: String(copy.qrToken || ''),
    hashVersion: copy.hashVersion || 1,
    hashSha256: String(copy.hashSha256 || ''),
    dispositionNote: String(copy.dispositionNote || ''),
    revisionNotes: String(copy.revisionNotes || ''),
    secretaryApproval: copy.secretaryApproval || null,
    pelaksanaApproval: copy.pelaksanaApproval || null,
    ketuaApproval: copy.ketuaApproval || null,
    pembinaApproval: copy.pembinaApproval || null,
    revokedReason: copy.revokedReason || '',
    revokedBy: copy.revokedBy || '',
    revokedRole: copy.revokedRole || '',
    revokedAt: copy.revokedAt || '',
    revokedAtIso: copy.revokedAtIso || null,
    ...copy,
    clientRef: resolvedClientRef ? String(resolvedClientRef) : null,
    status: normalizedStatus
  };
}

function normalizeUserSchema(user) {
  if (!user || typeof user !== 'object') return user;
  const roleKey = String(user.role || 'sekretaris').trim();
  return {
    id: String(user.id || ''),
    role: roleKey,
    name: String(user.name || ''),
    idNum: String(user.idNum || ''),
    title: String(user.title || ''),
    dept: String(user.dept || ''),
    dutyDesc: String(user.dutyDesc || ''),
    email: String(user.email || ''),
    ...(user.createdBy ? { createdBy: String(user.createdBy) } : {}),
    salt: String(user.salt || ''),
    passwordHash: String(user.passwordHash || '')
  };
}

function createDefaultStore() {
  return {
    docs: JSON.parse(JSON.stringify(DEFAULT_DOCS)).map(normalizeDocumentSchema),
    users: JSON.parse(JSON.stringify(DEFAULT_USERS)).map(normalizeUserSchema),
    securityLogs: JSON.parse(JSON.stringify(DEFAULT_LOGS)),
    attachments: {},
    revokedTokens: []
  };
}

async function kvGet(key) {
  const kv = getKvConfig();
  if (kv) {
    const res = await fetch(kv.url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${kv.token}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(['GET', key])
    });
    if (!res.ok) return null;
    const body = await res.json();
    if (!body || body.result == null) return null;
    return typeof body.result === 'string' ? JSON.parse(body.result) : body.result;
  }
  const client = getRedisClient();
  if (!client) return null;
  const raw = await client.get(key);
  if (raw == null) return null;
  return JSON.parse(raw);
}

async function kvSet(key, value) {
  const kv = getKvConfig();
  if (kv) {
    const res = await fetch(kv.url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${kv.token}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(['SET', key, JSON.stringify(value)])
    });
    return res.ok;
  }
  const client = getRedisClient();
  if (!client) return false;
  await client.set(key, JSON.stringify(value));
  return true;
}

async function kvDelete(key) {
  const kv = getKvConfig();
  if (kv) {
    const res = await fetch(kv.url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${kv.token}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(['DEL', key])
    });
    return res.ok;
  }
  const client = getRedisClient();
  if (!client) return false;
  await client.del(key);
  return true;
}

const memoryAttachments = new Map();
let storeWriteChain = Promise.resolve();

function attachmentFilePath(docId) {
  const safeId = String(docId || '').replace(/[^a-zA-Z0-9_-]/g, '_');
  return path.join(TMP_DIR, `validin_att_${safeId}.b64`);
}

async function loadAttachment(docId, store = null) {
  if (memoryAttachments.has(docId)) return memoryAttachments.get(docId);
  if (store && store.attachments && store.attachments[docId]) {
    return store.attachments[docId];
  }
  if (hasRemoteKv()) {
    try {
      const remoteB64 = await kvGet(`validin:att:${docId}`);
      if (typeof remoteB64 === 'string' && remoteB64.length > 0) {
        memoryAttachments.set(docId, remoteB64);
        return remoteB64;
      }
    } catch (_) {}
  }
  try {
    const p = attachmentFilePath(docId);
    if (fs.existsSync(p)) {
      const b64 = fs.readFileSync(p, 'utf8');
      memoryAttachments.set(docId, b64);
      return b64;
    }
  } catch (_) {}
  return null;
}

async function saveAttachment(docId, base64) {
  memoryAttachments.set(docId, base64);
  try {
    fs.writeFileSync(attachmentFilePath(docId), base64, 'utf8');
  } catch (_) {}
  try {
    await kvSet(`validin:att:${docId}`, base64);
  } catch (_) {}
}

async function deleteAttachment(docId, store = null) {
  memoryAttachments.delete(docId);
  if (store && store.attachments) {
    delete store.attachments[docId];
  }
  try {
    const p = attachmentFilePath(docId);
    if (fs.existsSync(p)) fs.unlinkSync(p);
  } catch (_) {}
  try {
    await kvDelete(`validin:att:${docId}`);
  } catch (_) {}
}

function pruneExpiredLoginFailures(now = Date.now()) {
  if (loginFailures.size < 200) return;
  for (const [k, v] of loginFailures.entries()) {
    if (now >= v.resetAt) {
      loginFailures.delete(k);
    }
  }
}

async function loadStore() {
  if (hasRemoteKv()) {
    try {
      const remote = await kvGet('validin:store:v2');
      if (remote && Array.isArray(remote.docs)) {
        memoryStore = {
          docs: remote.docs.map(normalizeDocumentSchema),
          users: ensureDefaultUsers(
            Array.isArray(remote.users) && remote.users.length ? remote.users : JSON.parse(JSON.stringify(DEFAULT_USERS))
          ).map(normalizeUserSchema),
          securityLogs: Array.isArray(remote.securityLogs) ? remote.securityLogs : JSON.parse(JSON.stringify(DEFAULT_LOGS)),
          attachments: remote.attachments && typeof remote.attachments === 'object' ? remote.attachments : {},
          revokedTokens: Array.isArray(remote.revokedTokens) ? remote.revokedTokens : []
        };
        return memoryStore;
      }
      // Boot pertama kali pada KV/Redis kosong: seed & simpan supaya semua instance berbagi data yang sama
      const seeded = createDefaultStore();
      await kvSet('validin:store:v2', seeded);
      memoryStore = seeded;
      return memoryStore;
    } catch (_) {
      if (memoryStore) return memoryStore;
    }
  } else if (memoryStore) {
    return memoryStore;
  }

  try {
    if (fs.existsSync(TMP_STORE_PATH)) {
      const parsed = JSON.parse(fs.readFileSync(TMP_STORE_PATH, 'utf8'));
      if (parsed && Array.isArray(parsed.docs)) {
        memoryStore = {
          docs: parsed.docs.map(normalizeDocumentSchema),
          users: ensureDefaultUsers(
            Array.isArray(parsed.users) && parsed.users.length ? parsed.users : JSON.parse(JSON.stringify(DEFAULT_USERS))
          ).map(normalizeUserSchema),
          securityLogs: Array.isArray(parsed.securityLogs) ? parsed.securityLogs : JSON.parse(JSON.stringify(DEFAULT_LOGS)),
          attachments: parsed.attachments && typeof parsed.attachments === 'object' ? parsed.attachments : {},
          revokedTokens: Array.isArray(parsed.revokedTokens) ? parsed.revokedTokens : []
        };
        return memoryStore;
      }
    } else if (fs.existsSync(LEGACY_TMP_PATH)) {
      const legacyDocs = JSON.parse(fs.readFileSync(LEGACY_TMP_PATH, 'utf8'));
      if (Array.isArray(legacyDocs) && legacyDocs.length > 0) {
        const fresh = createDefaultStore();
        fresh.docs = legacyDocs;
        memoryStore = fresh;
        return memoryStore;
      }
    }
  } catch (_) {}

  memoryStore = createDefaultStore();
  return memoryStore;
}

async function saveStore(store) {
  memoryStore = store;
  const runWrite = async () => {
    try {
      fs.writeFileSync(TMP_STORE_PATH, JSON.stringify(store), 'utf8');
    } catch (_) {}
    try {
      await kvSet('validin:store:v2', store);
    } catch (_) {}
  };
  storeWriteChain = storeWriteChain.then(runWrite, runWrite);
  return storeWriteChain;
}

function hashTokenDigest(token) {
  return crypto.createHash('sha256').update(String(token || '')).digest('hex').slice(0, 32);
}

function signAuthToken(user) {
  const payload = {
    sub: user.id,
    role: user.role,
    name: user.name,
    idNum: user.idNum,
    email: user.email,
    jti: crypto.randomBytes(6).toString('hex'),
    iat: Date.now(),
    exp: Date.now() + TOKEN_TTL_MS
  };
  const encoded = Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url');
  const sig = crypto.createHmac('sha256', AUTH_SECRET).update(encoded).digest('base64url');
  return `${encoded}.${sig}`;
}

function verifyAuthToken(token, store = null) {
  if (!token || typeof token !== 'string' || !token.includes('.')) return null;
  if (store && Array.isArray(store.revokedTokens) && store.revokedTokens.includes(hashTokenDigest(token))) {
    return null;
  }
  const parts = token.split('.');
  if (parts.length !== 2) return null;
  const [encoded, providedSig] = parts;
  const expectedSig = crypto.createHmac('sha256', AUTH_SECRET).update(encoded).digest('base64url');
  const a = Buffer.from(providedSig, 'utf8');
  const b = Buffer.from(expectedSig, 'utf8');
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const payload = JSON.parse(Buffer.from(encoded, 'base64url').toString('utf8'));
    if (!payload.exp || payload.exp < Date.now()) return null;
    return payload;
  } catch (_) {
    return null;
  }
}

async function authenticateIfPresent(req, res, next) {
  const store = await loadStore();
  const header = req.headers.authorization || '';
  if (header.startsWith('Bearer ')) {
    const rawToken = header.slice(7).trim();
    const verified = verifyAuthToken(rawToken, store);
    if (!verified) {
      return res.status(401).json({
        status: 'error',
        message: 'Sesi tidak valid atau telah dicabut, silakan login kembali.'
      });
    }
    req.authUser = verified;
    req.rawToken = rawToken;
  } else if (req.headers['x-client-type'] === 'mobile') {
    return res.status(401).json({
      status: 'error',
      message: 'Sesi tidak valid, silakan login kembali terlebih dahulu.'
    });
  }
  next();
}

function requireAuth(req, res) {
  if (!req.authUser) {
    res.status(401).json({
      status: 'error',
      message: 'Sesi login diperlukan untuk melakukan tindakan ini.'
    });
    return false;
  }
  return true;
}

function parseTimeRangeMinutes(str) {
  const m = String(str || '').match(/(\d{1,2})[:.](\d{2})\s*[-–—s/d]+\s*(\d{1,2})[:.](\d{2})/i);
  if (!m) return null;
  const startH = Number(m[1]);
  const startM = Number(m[2]);
  const endH = Number(m[3]);
  const endM = Number(m[4]);
  if (startH > 23 || endH > 24 || startM > 59 || endM > 59) return null;
  return { start: startH * 60 + startM, end: endH * 60 + endM };
}

function normalizeScheduleKey(str) {
  return String(str || '').trim().toLowerCase().replace(/\s+/g, ' ');
}

function normalizeRegNumberKey(val) {
  return String(val || '')
    .trim()
    .replace(/\s*\/\s*/g, '/')
    .replace(/\s+/g, ' ')
    .toLowerCase();
}

function isRoomBookingType(typeStr) {
  const t = String(typeStr || '').toLowerCase();
  return t.includes('tempat') || t.includes('gedung') || t.includes('ruang') || t.includes('fasilitas') || t.includes('alat');
}

function getWibCalendarToday() {
  const now = new Date();
  try {
    const parts = new Intl.DateTimeFormat('en-US', {
      timeZone: 'Asia/Jakarta',
      year: 'numeric',
      month: 'numeric',
      day: 'numeric'
    }).formatToParts(now);
    return {
      year: Number(parts.find((p) => p.type === 'year')?.value || now.getUTCFullYear()),
      month: Number(parts.find((p) => p.type === 'month')?.value || (now.getUTCMonth() + 1)),
      day: Number(parts.find((p) => p.type === 'day')?.value || now.getUTCDate())
    };
  } catch (_) {
    const wib = new Date(now.getTime() + 7 * 60 * 60 * 1000);
    return { year: wib.getUTCFullYear(), month: wib.getUTCMonth() + 1, day: wib.getUTCDate() };
  }
}

function compareCalDates(a, b) {
  if (!a || !b) return 0;
  if (a.year !== b.year) return a.year - b.year;
  if (a.month !== b.month) return a.month - b.month;
  return a.day - b.day;
}

function parseIndonesianEventEnd(str) {
  const raw = String(str || '').trim();
  if (!raw || /menyesuaikan/i.test(raw)) return null;

  const monthMap = {
    januari: 1, jan: 1,
    februari: 2, feb: 2, pebruari: 2,
    maret: 3, mar: 3,
    april: 4, apr: 4,
    mei: 5,
    juni: 6, jun: 6,
    juli: 7, jul: 7,
    agustus: 8, agt: 8, ags: 8, agu: 8, aug: 8,
    september: 9, sep: 9, sept: 9,
    oktober: 10, okt: 10, oct: 10,
    november: 11, nov: 11, nopember: 11,
    desember: 12, des: 12, dec: 12
  };
  const parsedDates = [];
  const defaultYearMatch = raw.match(/\b(20\d{2})\b/);
  const fallbackYear = defaultYearMatch ? Number(defaultYearMatch[1]) : getWibCalendarToday().year;

  // Match "27 September 2026" or "27 September" (using trailing year)
  const idRegex = /(\d{1,2})\s*(?:[-–—s/d]+\s*(\d{1,2})\s*)?(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s*(20\d{2})?/gi;
  let m;
  while ((m = idRegex.exec(raw)) !== null) {
    const day = Number(m[2] || m[1]);
    const month = monthMap[m[3].toLowerCase()];
    const year = m[4] ? Number(m[4]) : fallbackYear;
    if (month && day >= 1 && day <= 31) {
      parsedDates.push({ year, month, day });
    }
  }

  // Also support ISO YYYY-MM-DD
  const isoMatch = raw.match(/\b(20\d{2})-(\d{1,2})-(\d{1,2})\b/);
  if (isoMatch) {
    parsedDates.push({ year: Number(isoMatch[1]), month: Number(isoMatch[2]), day: Number(isoMatch[3]) });
  }

  if (parsedDates.length === 0) return null;
  parsedDates.sort(compareCalDates);
  return parsedDates[parsedDates.length - 1];
}

const ROMAN_MONTHS = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'];
const INDONESIAN_DAYS_LIST = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
const INDONESIAN_MONTHS_LIST = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
];

function getCalendarMonthMap() {
  return {
    januari: 1, jan: 1,
    februari: 2, feb: 2, pebruari: 2,
    maret: 3, mar: 3,
    april: 4, apr: 4,
    mei: 5,
    juni: 6, jun: 6,
    juli: 7, jul: 7,
    agustus: 8, agt: 8, ags: 8, agu: 8, aug: 8,
    september: 9, sep: 9, sept: 9,
    oktober: 10, okt: 10, oct: 10,
    november: 11, nov: 11, nopember: 11,
    desember: 12, des: 12, dec: 12
  };
}

function isRealCalendarDate(year, month, day) {
  if (!Number.isInteger(year) || !Number.isInteger(month) || !Number.isInteger(day)) return false;
  if (month < 1 || month > 12 || day < 1 || day > 31) return false;
  const dt = new Date(year, month - 1, day);
  return dt.getFullYear() === year && dt.getMonth() === month - 1 && dt.getDate() === day;
}

function validateStrictCalendarDate(eventDateStr) {
  const raw = String(eventDateStr || '').trim();
  if (!raw) {
    return { ok: false, message: 'Hari dan tanggal kegiatan wajib diisi.' };
  }
  if (/menyesuaikan/i.test(raw)) {
    return { ok: false, message: 'Tanggal pelaksanaan harus berupa tanggal kalender yang pasti.' };
  }

  const monthMap = getCalendarMonthMap();
  const parsedList = [];
  const defaultYearMatch = raw.match(/\b(20\d{2})\b/);
  const fallbackYear = defaultYearMatch ? Number(defaultYearMatch[1]) : getWibCalendarToday().year;

  const idRegex = /(?:(minggu|senin|selasa|rabu|kamis|jumat|sabtu)\s*(?:,\s*)?)?(\d{1,2})\s*(?:[-–—s/d]+\s*(\d{1,2})\s*)?(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s*(20\d{2})?/gi;
  let m;
  while ((m = idRegex.exec(raw)) !== null) {
    const dayNameRaw = m[1] ? m[1].toLowerCase() : null;
    const d1 = Number(m[2]);
    const d2 = m[3] ? Number(m[3]) : null;
    const month = monthMap[m[4].toLowerCase()];
    const year = m[5] ? Number(m[5]) : fallbackYear;

    if (!isRealCalendarDate(year, month, d1) || (d2 !== null && !isRealCalendarDate(year, month, d2))) {
      return { ok: false, message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
    }
    if (dayNameRaw) {
      const actualDayName = INDONESIAN_DAYS_LIST[new Date(year, month - 1, d1).getDay()].toLowerCase();
      if (dayNameRaw !== actualDayName) {
        return { ok: false, message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
      }
    }
    parsedList.push({ year, month, day: d2 || d1 });
  }

  // Also verify paired multiple day names before dates, e.g. "Minggu dan Sabtu, 27 September dan 3 Oktober 2026"
  const leadingDaysMatch = raw.match(/^([A-Za-z,\s]+?),\s*(?=\d)/);
  if (leadingDaysMatch && parsedList.length > 0) {
    const dayTokens = leadingDaysMatch[1].match(/\b(minggu|senin|selasa|rabu|kamis|jumat|sabtu)\b/gi) || [];
    if (dayTokens.length > 0 && dayTokens.length <= parsedList.length) {
      for (let i = 0; i < dayTokens.length; i++) {
        const dt = new Date(parsedList[i].year, parsedList[i].month - 1, parsedList[i].day);
        const expectedDay = INDONESIAN_DAYS_LIST[dt.getDay()].toLowerCase();
        if (dayTokens[i].toLowerCase() !== expectedDay) {
          return { ok: false, message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
        }
      }
    }
  }

  const isoMatch = raw.match(/\b(20\d{2})-(\d{1,2})-(\d{1,2})\b/);
  if (isoMatch) {
    const y = Number(isoMatch[1]);
    const mo = Number(isoMatch[2]);
    const d = Number(isoMatch[3]);
    if (!isRealCalendarDate(y, mo, d)) {
      return { ok: false, message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
    }
    parsedList.push({ year: y, month: mo, day: d });
  }

  if (parsedList.length === 0) {
    return { ok: false, message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
  }
  return { ok: true, dates: parsedList };
}

function validateStrictTimeRange(eventTimeStr) {
  const raw = String(eventTimeStr || '').trim();
  if (!raw) {
    return { ok: false, message: 'Waktu pelaksanaan kegiatan wajib diisi.' };
  }
  const untilDoneMatch = raw.match(/^(\d{1,2})[:.](\d{2})\s*(?:WIB\s*)?(?:[-–—]|s\.?\s*d\.?|sampai(?:\s+dengan)?)\s*selesai$/i);
  if (untilDoneMatch) {
    const sh = Number(untilDoneMatch[1]);
    const sm = Number(untilDoneMatch[2]);
    if (sh < 0 || sh > 23 || sm < 0 || sm > 59) {
      return { ok: false, message: 'Jam mulai tidak valid (wajib 00.00 - 23.59 WIB).' };
    }
    return { ok: true, start: sh * 60 + sm, untilDone: true };
  }
  const rangeMatch = raw.match(/^(\d{1,2})[:.](\d{2})\s*[-–—]\s*(\d{1,2})[:.](\d{2})(?:\s*WIB)?$/i)
    || raw.match(/(\d{1,2})[:.](\d{2})\s*(?:[-–—]|s\.?\s*d\.?)\s*(\d{1,2})[:.](\d{2})/i);
  if (!rangeMatch) {
    return { ok: false, message: 'Format waktu tidak valid. Gunakan format 24 jam (00.00 - 23.59 WIB).' };
  }
  const sh = Number(rangeMatch[1]);
  const sm = Number(rangeMatch[2]);
  const eh = Number(rangeMatch[3]);
  const em = Number(rangeMatch[4]);
  if (sh < 0 || sh > 23 || eh < 0 || eh > 23 || sm < 0 || sm > 59 || em < 0 || em > 59) {
    return { ok: false, message: 'Jam kegiatan tidak valid: Wajib dalam rentang 00.00 - 23.59 WIB.' };
  }
  const start = sh * 60 + sm;
  const end = eh * 60 + em;
  if (end <= start) {
    return { ok: false, message: 'Jam selesai kegiatan harus setelah jam mulai.' };
  }
  return { ok: true, start, end };
}

function resolveLetterMonthYear(letterDateStr) {
  const todayWib = getWibCalendarToday();
  if (letterDateStr) {
    const cal = parseIndonesianEventEnd(letterDateStr);
    if (cal && isRealCalendarDate(cal.year, cal.month, cal.day)) {
      return { month: cal.month, year: cal.year, display: String(letterDateStr).trim() };
    }
  }
  return {
    month: todayWib.month,
    year: todayWib.year,
    display: `${todayWib.day} ${INDONESIAN_MONTHS_LIST[todayWib.month - 1]} ${todayWib.year}`
  };
}

function validateOfficialRegNumber(regNumberStr, letterDateStr) {
  const clean = String(regNumberStr || '').trim().replace(/\s*\/\s*/g, '/').replace(/\s+/g, ' ');
  if (!clean) return { ok: true };
  const pattern = /^(\d{3}(?:\.[A-Za-z0-9]{1,2})?)\/([A-Za-z]{1,4})\/([A-Za-z]{2,4})\/HIMATIF\/UNTIDAR\/(I|II|III|IV|V|VI|VII|VIII|IX|X|XI|XII)\/(\d{4})$/i;
  const match = clean.match(pattern);
  if (!match) {
    return {
      ok: false,
      message: `Format nomor surat "${clean}" tidak sesuai standar resmi (3 digit/Kode/Kode/HIMATIF/UNTIDAR/BulanRomawi/Tahun, contoh: 024/E/PH/HIMATIF/UNTIDAR/XII/2026).`
    };
  }
  const ref = resolveLetterMonthYear(letterDateStr);
  const expectedRoman = ROMAN_MONTHS[ref.month - 1];
  const actualRoman = match[4].toUpperCase();
  const actualYear = Number(match[5]);
  if (actualRoman !== expectedRoman || actualYear !== ref.year) {
    return {
      ok: false,
      message: `Nomor surat "${clean}" tidak sinkron dengan tanggal pembuatan surat (${ref.display}): wajib memakai "/${expectedRoman}/${ref.year}", bukan "/${actualRoman}/${actualYear}".`
    };
  }
  return { ok: true, clean };
}

function validateCleanFormalText(value, { allowNewlines = false } = {}) {
  const raw = String(value ?? '');
  const trimmed = raw.trim();
  if (!trimmed) return { ok: true, clean: '' };
  const controlOrHiddenRe = allowNewlines
    ? /[\u0000-\u0009\u000B\u000C\u000E-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]/
    : /[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]/;
  if (controlOrHiddenRe.test(raw)) {
    return {
      ok: false,
      message: 'mengandung emoji, karakter tak terlihat, atau karakter kontrol yang tidak diperbolehkan pada dokumen resmi.'
    };
  }
  const normalized = allowNewlines
    ? trimmed.replace(/\r\n/g, '\n')
    : trimmed.replace(/\s+/g, ' ');
  const allowedRe = allowNewlines
    ? /^[A-Za-z0-9\u00C0-\u024F \n.,;:()\/\-–—&'+%"]+$/
    : /^[A-Za-z0-9\u00C0-\u024F .,;:()\/\-–—&'+%"]+$/;
  if (!allowedRe.test(normalized)) {
    return {
      ok: false,
      message: 'mengandung emoji atau simbol tidak standar. Gunakan huruf, angka, dan tanda baca resmi saja.'
    };
  }
  return { ok: true, clean: normalized };
}

function validateFormalLetterFields({
  title,
  eventName,
  destination,
  location,
  borrowedItems,
  contactName,
  participantName,
  participantNim
}) {
  const errors = {};
  const countWords = (s) => String(s || '').trim().split(/\s+/).filter((w) => w.replace(/[^A-Za-z0-9]/g, '').length >= 2).length;
  const hasRepeatNoise = (s) => /(.)\1{4,}/.test(String(s || ''));

  const cleanTitle = String(title || '').trim();
  const titleCharCheck = validateCleanFormalText(title);
  if (!titleCharCheck.ok) {
    errors.title = [`Perihal surat ${titleCharCheck.message}`];
  } else if (cleanTitle.length < 10 || countWords(cleanTitle) < 3 || hasRepeatNoise(cleanTitle)) {
    errors.title = ['Perihal surat harus jelas dan formal (minimal 10 karakter dan 3 kata bermakna).'];
  }

  const cleanEvent = String(eventName || '').trim();
  const eventCharCheck = validateCleanFormalText(eventName);
  if (!eventCharCheck.ok) {
    errors.eventName = [`Nama kegiatan ${eventCharCheck.message}`];
  } else if (cleanEvent.length < 8 || countWords(cleanEvent) < 2 || hasRepeatNoise(cleanEvent)) {
    errors.eventName = ['Nama program kerja/kegiatan harus lengkap dan jelas (minimal 8 karakter dan 2 kata).'];
  }

  if (destination !== undefined) {
    const cleanDest = String(destination || '').trim();
    const destCharCheck = validateCleanFormalText(destination);
    const hasRecipientCue = /\b(yth|dekan|wakil|rektor|kepala|ketua|pembina|dosen|pengelola|laboran|bapak|ibu|unit|bagian|fakultas|universitas|tidar|untidar|himatif|ormawa|ft|satpam|keamanan)\b/i.test(cleanDest);
    if (!destCharCheck.ok) {
      errors.destination = [`Tujuan surat ${destCharCheck.message}`];
    } else if (cleanDest.length < 10 || countWords(cleanDest) < 2 || !hasRecipientCue || hasRepeatNoise(cleanDest)) {
      errors.destination = ['Tujuan surat harus mencantumkan sapaan/jabatan resmi kampus (mis. Yth. Dekan Fakultas Teknik di Universitas Tidar).'];
    }
  }

  const cleanLoc = String(location || '').trim();
  const locCharCheck = validateCleanFormalText(location);
  const hasVenueCue = /\b(gedung|ruang|ruangan|kelas|auditorium|lab|laboratorium|aula|ft|untidar|kampus|lapangan|taman|lantai|hall|masjid|perpustakaan|sekretariat|himatif|pendopo|gsg|pos|e\.?\d+|r\.?\d+)\b/i.test(cleanLoc);
  if (!locCharCheck.ok) {
    errors.location = [`Tempat/lokasi ${locCharCheck.message}`];
  } else if (cleanLoc.length < 6 || (!hasVenueCue && countWords(cleanLoc) < 2) || hasRepeatNoise(cleanLoc)) {
    errors.location = ['Tempat/lokasi harus berupa ruangan atau lokasi kegiatan resmi yang valid (mis. Gedung FT 03 Ruang Kelas E.03.3.04).'];
  }

  if (borrowedItems !== undefined && String(borrowedItems || '').trim() !== '') {
    const cleanItems = String(borrowedItems || '').trim();
    const itemsCharCheck = validateCleanFormalText(borrowedItems);
    if (!itemsCharCheck.ok) {
      errors.borrowedItems = [`Rincian permohonan ${itemsCharCheck.message}`];
    } else if (cleanItems.length < 8 || countWords(cleanItems) < 2 || hasRepeatNoise(cleanItems)) {
      errors.borrowedItems = ['Keterangan/rincian permohonan harus jelas dan formal (minimal 8 karakter dan 2 kata).'];
    }
  }

  if (contactName !== undefined && String(contactName || '').trim() !== '') {
    const cleanCpName = String(contactName).replace(/\s+/g, ' ').trim();
    if (
      /[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]/.test(String(contactName)) ||
      !/^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .,'-]*[A-Za-z\u00C0-\u024F.]$/.test(cleanCpName) ||
      cleanCpName.length < 2 ||
      cleanCpName.length > 80
    ) {
      errors.contactName = ['Nama narahubung CP hanya boleh berisi huruf alfabet dan tanda baca nama yang wajar (tanpa emoji, angka, atau karakter aneh).'];
    }
  }

  if (participantName !== undefined && String(participantName || '').trim() !== '') {
    const cleanPartName = String(participantName).replace(/\s+/g, ' ').trim();
    if (
      /[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]/.test(String(participantName)) ||
      !/^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .,'-]*[A-Za-z\u00C0-\u024F.]$/.test(cleanPartName) ||
      cleanPartName.length < 3 ||
      cleanPartName.length > 100
    ) {
      errors.participantName = ['Nama mahasiswa yang diizinkan hanya boleh berisi huruf alfabet yang valid (tanpa emoji, angka, atau karakter aneh).'];
    }
  }

  if (participantNim !== undefined && String(participantNim || '').trim() !== '') {
    const cleanPartNim = String(participantNim).replace(/[\s.\-]/g, '');
    if (!/^[0-9]{10}$/.test(cleanPartNim)) {
      errors.participantNim = ['NPM mahasiswa yang diizinkan harus tepat 10 digit angka.'];
    }
  }

  return errors;
}

function validateScheduleChronology(eventDateStr, letterDateStr) {
  const calCheck = validateStrictCalendarDate(eventDateStr);
  if (!calCheck.ok) {
    return calCheck;
  }
  const endCal = parseIndonesianEventEnd(eventDateStr);
  if (!endCal) return { ok: true };
  const todayWib = getWibCalendarToday();
  if (endCal.year < todayWib.year) {
    return {
      ok: false,
      message: `Tanggal kegiatan (${eventDateStr}) tidak valid karena tahun acara sudah terlewat.`
    };
  }
  if (letterDateStr) {
    const letterCal = parseIndonesianEventEnd(letterDateStr);
    if (letterCal && compareCalDates(endCal, letterCal) < 0) {
      return {
        ok: false,
        message: 'Tanggal kegiatan tidak boleh lebih awal dari tanggal pembuatan surat.'
      };
    }
  }
  return { ok: true };
}

const ROLE_LABELS_ID = {
  sekretaris: 'Sekretaris Panitia',
  ketua_pelaksana: 'Ketua Pelaksana',
  ketua_himatif: 'Ketua HIMATIF',
  wadek: 'Wakil Dekan FT'
};

function normalizeName(name) {
  return String(name || '').trim().replace(/\s+/g, ' ').toLowerCase();
}

function stripAcademicTitles(name) {
  return String(name || '')
    .toLowerCase()
    .replace(/\b(prof|dr|ir|h|hj|drs|dra|s\.?\s*t|m\.?\s*t|s\.?\s*kom|m\.?\s*kom|s\.?\s*si|m\.?\s*si|m\.?\s*sc|ph\.?\s*d|s\.?\s*pd|m\.?\s*pd|m\.?\s*eng)\b\.?/gi, ' ')
    .replace(/[.,]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function normalizeIdNumber(id) {
  return String(id || '').replace(/[\s.\-,]+/g, '').trim().toUpperCase();
}

function validateOfficialIdFormat(role, rawId) {
  const clean = String(rawId || '').trim();
  const label = ROLE_LABELS_ID[role] || role;
  if (!clean) {
    return { ok: false, message: `Nomor Induk (${label}) wajib diisi.` };
  }
  const compact = clean.replace(/[\s.\-]/g, '');
  if (/[A-Za-z]/.test(compact) || !/^\d+$/.test(compact)) {
    return {
      ok: false,
      message: `Format Nomor Induk (${label}) tidak valid: NIP/NPM tidak boleh mengandung huruf atau simbol non-angka ("${clean}").`
    };
  }
  if (role === 'wadek') {
    if (!/^\d{18}$/.test(compact)) {
      return {
        ok: false,
        message: `Format NIP ${label} tidak valid ("${clean}"): NIP ASN wajib tepat 18 digit angka.`
      };
    }
    return { ok: true, idNum: compact };
  }
  if (role === 'sekretaris' || role === 'ketua_pelaksana' || role === 'ketua_himatif') {
    if (!/^\d{10}$/.test(compact)) {
      return {
        ok: false,
        message: `Format NPM ${label} tidak valid ("${clean}"): NPM mahasiswa UNTIDAR wajib tepat 10 digit angka.`
      };
    }
    return { ok: true, idNum: compact };
  }
  return { ok: true, idNum: compact };
}

function findOfficialInAnyRole(users, name, idNum) {
  const list = (Array.isArray(users) ? users : []).filter(
    (u) => u && ROLE_LABELS_ID[u.role]
  );
  const targetId = normalizeIdNumber(idNum);
  const targetName = normalizeName(name);
  const targetCore = stripAcademicTitles(name);

  if (targetId) {
    const byId = list.find((u) => normalizeIdNumber(u.idNum) === targetId);
    if (byId) return byId;
  }
  if (targetName) {
    const byName = list.find((u) => normalizeName(u.name) === targetName);
    if (byName) return byName;
  }
  if (targetCore && targetCore.length >= 6) {
    const byCore = list.find((u) => stripAcademicTitles(u.name) === targetCore);
    if (byCore) return byCore;
  }
  return null;
}

function validateOfficialRoleBinding(users, expectedRole, rawName, rawId) {
  const cleanName = String(rawName || '').trim();
  const cleanId = String(rawId || '').trim();
  const targetName = normalizeName(cleanName);
  const targetId = normalizeIdNumber(cleanId);
  const targetCore = stripAcademicTitles(cleanName);
  const roleLabel = ROLE_LABELS_ID[expectedRole] || expectedRole;
  const roleUsers = (Array.isArray(users) ? users : []).filter(
    (u) => u && u.role === expectedRole
  );

  // 1. Deteksi pejabat valid yang tertukar posisi jabatannya (Role-to-Person Binding)
  const crossMatch = findOfficialInAnyRole(users, cleanName, cleanId);
  if (crossMatch && crossMatch.role !== expectedRole) {
    // Pastikan nama atau ID benar-benar bertabrakan dengan pejabat peran lain, bukan kebetulan
    const exactMatchInRole = roleUsers.find(
      (u) => normalizeName(u.name) === targetName && normalizeIdNumber(u.idNum) === targetId
    );
    if (!exactMatchInRole) {
      return {
        ok: false,
        official: null,
        message: `Ketidaksesuaian Jabatan: ${crossMatch.name} terdaftar sebagai ${ROLE_LABELS_ID[crossMatch.role]}, bukan ${roleLabel}.`
      };
    }
  }

  // 2. Validasi struktur digit NPM (10) / NIP (18)
  const idCheck = validateOfficialIdFormat(expectedRole, cleanId);
  if (!idCheck.ok) {
    return { ok: false, official: null, message: idCheck.message };
  }

  // 3. Validasi khusus gelar akademik pejabat dosen/fakultas (wadek)
  if (expectedRole === 'wadek') {
    const canonicalWadek = roleUsers.find((u) => normalizeIdNumber(u.idNum) === idCheck.idNum)
      || roleUsers.find((u) => stripAcademicTitles(u.name) === targetCore)
      || roleUsers[0];
    if (canonicalWadek && normalizeIdNumber(canonicalWadek.idNum) === idCheck.idNum) {
      if (normalizeName(canonicalWadek.name) !== targetName) {
        return {
          ok: false,
          official: null,
          message: `Validasi Gelar Akademik Gagal: Pejabat fakultas wajib mencantumkan nama lengkap beserta gelar akademik persis ("${canonicalWadek.name}"), bukan "${cleanName || '-'}".`
        };
      }
      return { ok: true, official: canonicalWadek };
    }
  }

  // 4. Pencocokan eksak pejabat terdaftar pada jabatan yang diharapkan
  const exactOfficial = roleUsers.find(
    (u) =>
      normalizeName(u.name) === targetName &&
      normalizeIdNumber(u.idNum) === idCheck.idNum
  );
  if (!exactOfficial) {
    return {
      ok: false,
      official: null,
      message: `Identitas ${roleLabel} ("${cleanName || '-'} · ${cleanId || '-'}") tidak cocok dengan pejabat resmi terdaftar pada jabatan ${roleLabel}.`
    };
  }
  return { ok: true, official: exactOfficial };
}

function findRegisteredOfficial(users, role, name, idNum) {
  const res = validateOfficialRoleBinding(users, role, name, idNum);
  return res.ok ? res.official : null;
}

function getCanonicalOfficial(users, role) {
  return (Array.isArray(users) ? users : []).find((u) => u && u.role === role) || null;
}

function getExpectedSignerFromDoc(doc, role) {
  if (!doc || typeof doc !== 'object') return { name: '', idNum: '' };
  switch (role) {
    case 'sekretaris':
      return {
        name: String(doc.secretaryName || '').trim(),
        idNum: String(doc.secretaryNim || '').trim()
      };
    case 'ketua_pelaksana':
      return {
        name: String(doc.submitterName || '').trim(),
        idNum: String(doc.submitterNim || '').trim()
      };
    case 'ketua_himatif':
      return {
        name: String(doc.ketuaName || 'Naufal Miftakhul Siddiq').trim(),
        idNum: String(doc.ketuaNim || '2440506060').trim()
      };
    case 'wadek':
      return {
        name: String(doc.pembinaName || 'Dr. Sigit Iswahyudi, S.T., M.T.').trim(),
        idNum: String(doc.pembinaNip || '197510302021211005').trim()
      };
    default:
      return { name: '', idNum: '' };
  }
}

function findRegisteredSecretaryOwner(users, docSecNim, docSecNameNorm) {
  const list = (Array.isArray(users) ? users : []).filter((u) => u && u.role === 'sekretaris');
  if (!list.length) return null;
  if (docSecNim) {
    const byNim = list.find((u) => normalizeIdNumber(u.idNum) === docSecNim);
    if (byNim) return byNim;
  }
  if (docSecNameNorm) {
    const byName = list.find((u) => normalizeName(u.name) === docSecNameNorm);
    if (byName) return byName;
  }
  return null;
}

function checkDocumentCreatorOwnership(doc, user, users = null) {
  if (!doc || typeof doc !== 'object' || !user) {
    return { ok: false, message: 'Gagal Menghapus: Data dokumen atau sesi pengguna tidak valid.' };
  }
  const userId = String(user.sub || user.id || '').trim();
  const userRole = String(user.role || '').trim().toLowerCase();
  const userNim = normalizeIdNumber(user.idNum);
  const userName = normalizeName(user.name);
  const docCreatorId = String(doc.createdById || '').trim();
  const docOwnerId = String(doc.ownerId || '').trim();
  const docSecNim = normalizeIdNumber(doc.secretaryNim);
  const docSecName = String(doc.secretaryName || '').trim();
  const docSecNameNorm = normalizeName(docSecName);
  const ownerDisplay = String(doc.createdByName || '').trim() || docSecName || (docSecNim ? `Sekretaris (${docSecNim})` : 'akun lain');
  const regSecOwner = findRegisteredSecretaryOwner(users, docSecNim, docSecNameNorm);

  // 1. Jika tercatat pembuat (createdById), cocokkan langsung dengan ID pembuat surat.
  if (docCreatorId) {
    if (!userId || docCreatorId !== userId) {
      const msg = userRole !== 'sekretaris'
        ? `Gagal Menghapus: Hanya Sekretaris Panitia atau akun pembuat surat yang berhak menghapus berkas milik ${ownerDisplay} (berkas milik panitia lain).`
        : `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${ownerDisplay} (berkas milik panitia lain).`;
      return { ok: false, ownerName: ownerDisplay, message: msg };
    }
    return { ok: true, ownerName: user.name || ownerDisplay };
  }

  // 2. Fallback dokumen lama sebelum createdById ada: cocokkan ownerId.
  if (docOwnerId) {
    if (!userId || docOwnerId !== userId) {
      return {
        ok: false,
        ownerName: ownerDisplay,
        message: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${ownerDisplay} (berkas milik panitia lain).`
      };
    }
    if (regSecOwner && normalizeIdNumber(regSecOwner.idNum) !== userNim) {
      return {
        ok: false,
        ownerName: regSecOwner.name || ownerDisplay,
        message: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${regSecOwner.name || ownerDisplay} (berkas milik panitia lain).`
      };
    }
    return { ok: true, ownerName: user.name || ownerDisplay };
  }

  // 3. Dokumen lama tanpa createdById & tanpa ownerId
  if (userRole !== 'sekretaris') {
    return {
      ok: false,
      ownerName: ownerDisplay,
      message: 'Akses ditolak: Hanya Sekretaris Panitia penyusun surat atau pembuat berkas yang berhak menghapus.'
    };
  }
  if (regSecOwner) {
    if (normalizeIdNumber(regSecOwner.idNum) !== userNim || normalizeName(regSecOwner.name) !== userName) {
      return {
        ok: false,
        ownerName: regSecOwner.name || ownerDisplay,
        message: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${regSecOwner.name || ownerDisplay} (berkas milik panitia lain).`
      };
    }
    return { ok: true, ownerName: user.name || ownerDisplay };
  }
  // Orphan dummy (mis. identitas PDF lama tidak terdaftar di basis data pejabat manapun) -> boleh dibersihkan Sekretaris aktif
  return { ok: true, ownerName: user.name || ownerDisplay };
}

function checkSecretaryOwnership(doc, user, users = null) {
  if (!doc || typeof doc !== 'object' || !user) {
    return { ok: false, message: 'Gagal Memproses: Data dokumen atau sesi pengguna tidak valid.' };
  }
  const userId = String(user.sub || user.id || '').trim();
  const userNim = normalizeIdNumber(user.idNum);
  const userName = normalizeName(user.name);
  const docCreatorId = String(doc.createdById || '').trim();
  const docOwnerId = String(doc.ownerId || '').trim();
  const docSecNim = normalizeIdNumber(doc.secretaryNim);
  const docSecName = String(doc.secretaryName || '').trim();
  const docSecNameNorm = normalizeName(docSecName);
  const ownerDisplay = docSecName || (docSecNim ? `Sekretaris (${docSecNim})` : 'Sekretaris lain');
  const regSecOwner = findRegisteredSecretaryOwner(users, docSecNim, docSecNameNorm);

  if (docCreatorId && userId && docCreatorId === userId) {
    return { ok: true, ownerName: user.name || ownerDisplay };
  }
  if (docOwnerId && userId && docOwnerId === userId) {
    if (!regSecOwner || normalizeIdNumber(regSecOwner.idNum) === userNim) {
      return { ok: true, ownerName: user.name || ownerDisplay };
    }
  }
  if (regSecOwner) {
    if (normalizeIdNumber(regSecOwner.idNum) !== userNim || normalizeName(regSecOwner.name) !== userName) {
      return {
        ok: false,
        ownerName: regSecOwner.name || ownerDisplay,
        message: `Akses ditolak: Surat ini dikelola oleh ${regSecOwner.name || ownerDisplay} (berkas milik panitia lain).`
      };
    }
    return { ok: true, ownerName: user.name || ownerDisplay };
  }
  if ((docSecNim && docSecNim === userNim) && (docSecNameNorm && docSecNameNorm === userName)) {
    return { ok: true, ownerName: user.name || ownerDisplay };
  }
  if (!docCreatorId && !docOwnerId && !regSecOwner) {
    return { ok: true, ownerName: user.name || ownerDisplay };
  }
  return {
    ok: false,
    ownerName: ownerDisplay,
    message: `Akses ditolak: Surat ini dikelola oleh ${ownerDisplay} (berkas milik panitia lain).`
  };
}

function assertExactSignerIdentity(doc, user, role, users = null) {
  const expected = getExpectedSignerFromDoc(doc, role);
  const activeName = String(user?.name || '').trim();
  const activeId = String(user?.idNum || '').trim();

  // 1. Cek format digit NIP (18) / NPM (10) & deteksi jabatan tertukar / gelar akademik pada berkas & akun
  const activeIdFmt = validateOfficialIdFormat(role, activeId);
  if (!activeIdFmt.ok) {
    return { ok: false, message: `Gagal Menandatangani: ${activeIdFmt.message}` };
  }
  if (Array.isArray(users)) {
    const expectedIdFmt = validateOfficialIdFormat(role, expected.idNum);
    const crossDoc = findOfficialInAnyRole(users, expected.name, expected.idNum);
    if (crossDoc && crossDoc.role !== role) {
      return {
        ok: false,
        message: `Gagal Menandatangani: Ketidaksesuaian Jabatan: ${crossDoc.name} terdaftar sebagai ${ROLE_LABELS_ID[crossDoc.role]}, bukan ${ROLE_LABELS_ID[role]}.`
      };
    }
    if (!expectedIdFmt.ok) {
      return { ok: false, message: `Gagal Menandatangani: ${expectedIdFmt.message}` };
    }
    if (role === 'wadek') {
      const canonicalWadek = getCanonicalOfficial(users, 'wadek');
      if (canonicalWadek && normalizeName(expected.name) !== normalizeName(canonicalWadek.name)) {
        return {
          ok: false,
          message: `Gagal Menandatangani: Validasi Gelar Akademik Gagal: Pejabat fakultas wajib mencantumkan nama lengkap beserta gelar akademik persis ("${canonicalWadek.name}"), bukan "${expected.name || '-'}".`
        };
      }
    }
    const crossUser = findOfficialInAnyRole(users, activeName, activeId);
    if (crossUser && crossUser.role !== role) {
      return {
        ok: false,
        message: `Gagal Menandatangani: Ketidaksesuaian Jabatan: ${crossUser.name} terdaftar sebagai ${ROLE_LABELS_ID[crossUser.role]}, bukan ${ROLE_LABELS_ID[role]}.`
      };
    }
  }

  // 2. Pencocokan eksak identitas di surat vs akun aktif
  const matched = Boolean(
    expected.name &&
    expected.idNum &&
    activeName &&
    activeId &&
    normalizeName(expected.name) === normalizeName(activeName) &&
    normalizeIdNumber(expected.idNum) === normalizeIdNumber(activeId)
  );
  if (!matched) {
    return {
      ok: false,
      message: `Gagal Menandatangani: Identitas penanda tangan pada surat tidak sesuai dengan akun Anda. Tercantum di surat: ${expected.name || '-'} (${expected.idNum || '-'}), sedangkan akun aktif Anda: ${activeName || '-'} (${activeId || '-'}).`
    };
  }

  // 3. Pengikatan akhir ke direktori pejabat resmi peran tersebut
  if (Array.isArray(users)) {
    const docBinding = validateOfficialRoleBinding(users, role, expected.name, expected.idNum);
    if (!docBinding.ok) {
      return { ok: false, message: `Gagal Menandatangani: ${docBinding.message}` };
    }
  }
  return { ok: true, expected };
}

function findRoomScheduleConflict(docs, candidate) {
  if (!isRoomBookingType(candidate.type)) return null;
  const candLoc = normalizeScheduleKey(candidate.location);
  const candDate = normalizeScheduleKey(candidate.eventDate);
  if (!candLoc || !candDate || candDate === 'menyesuaikan jadwal') return null;
  const candRange = parseTimeRangeMinutes(candidate.eventTime);

  for (const doc of docs) {
    if (doc.id === candidate.id) continue;
    if (
      doc.status === 'revisi' ||
      doc.status === 'perlu_revisi' ||
      doc.status === 'ditolak' ||
      doc.status === 'dicabut'
    ) continue;
    if (!isRoomBookingType(doc.type)) continue;
    if (normalizeScheduleKey(doc.location) !== candLoc) continue;
    if (normalizeScheduleKey(doc.eventDate) !== candDate) continue;

    const docRange = parseTimeRangeMinutes(doc.eventTime);
    if (candRange && docRange) {
      if (candRange.start < docRange.end && docRange.start < candRange.end) {
        return doc;
      }
    } else if (normalizeScheduleKey(doc.eventTime) === normalizeScheduleKey(candidate.eventTime)) {
      return doc;
    }
  }
  return null;
}

function formatDateID(dateInput = new Date()) {
  const now = dateInput instanceof Date ? dateInput : new Date(dateInput);
  const months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  try {
    const parts = new Intl.DateTimeFormat('en-US', {
      timeZone: 'Asia/Jakarta',
      year: 'numeric',
      month: 'numeric',
      day: 'numeric'
    }).formatToParts(now);
    const day = Number(parts.find((p) => p.type === 'day')?.value || now.getUTCDate());
    const monthIdx = Number(parts.find((p) => p.type === 'month')?.value || (now.getUTCMonth() + 1)) - 1;
    const year = Number(parts.find((p) => p.type === 'year')?.value || now.getUTCFullYear());
    return `${day} ${months[monthIdx] || months[0]} ${year}`;
  } catch (_) {
    const wib = new Date(now.getTime() + 7 * 60 * 60 * 1000);
    return `${wib.getUTCDate()} ${months[wib.getUTCMonth()]} ${wib.getUTCFullYear()}`;
  }
}

function sanitizePhoneDigits(val) {
  return String(val ?? '').replace(/\D/g, '');
}

function normalizeWhatsAppNumber(val) {
  const digits = sanitizePhoneDigits(val);
  if (!digits) return '';
  if (digits.startsWith('08')) {
    return `628${digits.slice(2)}`;
  }
  return digits;
}

function isValidWhatsAppE164(val) {
  const digits = sanitizePhoneDigits(val);
  if (!/^[0-9]{10,15}$/.test(digits)) return false;
  const normalized = normalizeWhatsAppNumber(digits);
  return /^[1-9][0-9]{9,14}$/.test(normalized);
}

function validatePdfAttachment(base64Str, fileName) {
  if (!base64Str) return { ok: true, buffer: null };
  if (typeof base64Str !== 'string') {
    return { ok: false, message: 'Format lampiran PDF tidak valid.' };
  }
  if (fileName && !String(fileName).trim().toLowerCase().endsWith('.pdf')) {
    return { ok: false, message: 'Anomali ekstensi file: Lampiran wajib berformat .pdf.' };
  }
  const cleanB64 = base64Str.includes(',') ? base64Str.split(',').pop() : base64Str;
  const buffer = Buffer.from(cleanB64, 'base64');
  if (buffer.length === 0 || buffer.length < 64) {
    return { ok: false, message: 'Anomali berkas: PDF kosong, terlalu kecil, atau rusak.' };
  }
  if (buffer.length > MAX_PDF_BYTES) {
    return { ok: false, message: 'Ukuran berkas PDF melebihi batas maksimal 5 MB.' };
  }
  const headWindow = buffer.subarray(0, Math.min(64, buffer.length)).toString('latin1').replace(/^\uFEFF/, '').trimStart();
  if (!/^%PDF-[12]\.\d/.test(headWindow)) {
    return {
      ok: false,
      message: 'Anomali header PDF: Berkas bukan dokumen PDF asli (penanda %PDF- tidak ditemukan).'
    };
  }
  const tailWindow = buffer.subarray(Math.max(0, buffer.length - 2048)).toString('latin1');
  if (!tailWindow.includes('%%EOF')) {
    return {
      ok: false,
      message: 'Anomali struktur PDF: Berkas rusak atau terpotong (penanda %%EOF tidak ditemukan).'
    };
  }
  const rawAscii = buffer.toString('latin1');
  if (/\/Encrypt\s+\d+\s+\d+\s+R\b/.test(rawAscii)) {
    return {
      ok: false,
      message: 'Anomali keamanan PDF: Berkas terkunci kata sandi/terenkripsi. Lepaskan kunci terlebih dahulu.'
    };
  }
  if (/\/(JavaScript|Launch)\b/.test(rawAscii) || /\/JS\s*[(<]/.test(rawAscii)) {
    return {
      ok: false,
      message: 'Anomali keamanan PDF: Berkas mengandung skrip aktif (/JavaScript atau /Launch) yang tidak diizinkan.'
    };
  }
  if (/(?:CamScanner|TapScanner|ClearScanner|Image2PDF|Adobe\s*Scan|Microsoft\s*Lens)/i.test(rawAscii)) {
    return {
      ok: false,
      message: 'Anomali dokumen: PDF hasil scan kamera/scanner (seperti CamScanner) ditolak. Gunakan PDF asli surat resmi.'
    };
  }
  const pageCountMatch =
    rawAscii.match(/<<[^<>]*\/Type\s*\/Pages\b[^<>]*\/Count\s+(\d+)[^<>]*>>/) ||
    rawAscii.match(/<<[^<>]*\/Count\s+(\d+)[^<>]*\/Type\s*\/Pages\b[^<>]*>>/);
  if (pageCountMatch) {
    const pages = Number(pageCountMatch[1]);
    if (pages < 1) {
      return {
        ok: false,
        message: 'Anomali halaman PDF: Berkas tidak memiliki halaman (0 halaman).'
      };
    }
  }
  return { ok: true, buffer, base64: cleanB64 };
}

// Health check
app.get(['/health', '/api/v1/health'], async (req, res) => {
  const store = await loadStore();
  res.json({
    status: 'healthy',
    system: 'ValidIn Vercel Serverless API',
    version: '0.4.0',
    storageMode: getKvConfig() ? 'vercel-kv' : (getRedisUrl() ? 'redis-url' : 'ephemeral-tmp'),
    documentsCount: store.docs.length
  });
});

// Auth endpoints
app.post('/api/v1/auth/login', async (req, res) => {
  const store = await loadStore();
  const identifier = req.body?.identifier ?? req.body?.nim_nip;
  const password = req.body?.password;
  const clientIp = String(req.headers['x-forwarded-for'] || req.socket?.remoteAddress || 'local').split(',')[0].trim();
  const rateKey = `${clientIp}:${String(identifier || 'anon').trim().toLowerCase()}`;
  const now = Date.now();
  const attempt = loginFailures.get(rateKey);

  if (attempt && attempt.count >= LOGIN_MAX_FAILURES && now < attempt.resetAt) {
    const retryAfter = Math.max(1, Math.ceil((attempt.resetAt - now) / 1000));
    res.setHeader('Retry-After', String(retryAfter));
    return res.status(429).json({
      status: 'error',
      message: `Terlalu banyak percobaan login gagal. Silakan tunggu ${retryAfter} detik sebelum mencoba kembali.`,
      retryAfter
    });
  }

  if (!identifier || !password) {
    return res.status(422).json({
      status: 'error',
      message: 'NPM/NIP/Email dan kata sandi wajib diisi.',
      errors: {
        ...(!identifier ? { identifier: ['NPM/NIP atau email wajib diisi.'] } : {}),
        ...(!password ? { password: ['PIN atau kata sandi wajib diisi.'] } : {})
      }
    });
  }

  const key = String(identifier).trim().toLowerCase();
  const user = store.users.find(
    (u) =>
      String(u.idNum).toLowerCase() === key ||
      String(u.email).toLowerCase() === key
  );

  if (!user || !verifyPassword(password, user.passwordHash, user.salt)) {
    pruneExpiredLoginFailures(now);
    const base = attempt && now < attempt.resetAt ? attempt : { count: 0, resetAt: now + LOGIN_WINDOW_MS };
    base.count += 1;
    loginFailures.set(rateKey, base);
    return res.status(401).json({
      status: 'error',
      message: !user
        ? 'Akun belum terdaftar. Hubungi Admin ValidIn untuk mendaftarkan akun Anda terlebih dahulu.'
        : 'PIN / Kata sandi tidak cocok.'
    });
  }

  loginFailures.delete(rateKey);
  const token = signAuthToken(user);
  res.json({
    status: 'success',
    data: {
      user: stripSensitiveUser(user),
      token,
      expiresIn: '7d'
    }
  });
});

app.post('/api/v1/auth/logout', authenticateIfPresent, async (req, res) => {
  const store = await loadStore();
  if (!req.authUser || !req.rawToken) {
    return res.status(401).json({
      status: 'error',
      message: 'Sesi tidak valid, silakan login kembali.'
    });
  }
  if (!Array.isArray(store.revokedTokens)) {
    store.revokedTokens = [];
  }
  const digest = hashTokenDigest(req.rawToken);
  if (!store.revokedTokens.includes(digest)) {
    store.revokedTokens.unshift(digest);
    if (store.revokedTokens.length > 500) {
      store.revokedTokens = store.revokedTokens.slice(0, 500);
    }
    await saveStore(store);
  }
  res.json({
    status: 'success',
    message: 'Berhasil keluar dan sesi token pada perangkat ini telah dicabut.'
  });
});

app.get('/api/v1/authority-officials', asyncHandler(async (req, res) => {
  const store = await loadStore();
  const allowedRoles = new Set(['sekretaris', 'ketua_pelaksana', 'ketua_himatif', 'wadek']);
  const list = (store.users || [])
    .filter((u) => u && allowedRoles.has(u.role))
    .map((u) => ({
      role: u.role,
      name: String(u.name || '').trim(),
      idNum: String(u.idNum || '').trim(),
      title: String(u.title || '').trim(),
      dept: String(u.dept || '').trim()
    }));
  res.json({ status: 'success', data: list });
}));

const VALID_ROLES = new Set([
  'sekretaris',
  'ketua_pelaksana',
  'ketua_himatif',
  'wadek',
  'satpam',
  'admin'
]);

const ROLE_DEFAULT_META = {
  sekretaris: {
    title: 'Sekretaris Panitia Kegiatan',
    dept: 'Mahasiswa Fakultas Teknik UNTIDAR',
    dutyDesc: 'Membuat dan mengunggah surat permohonan resmi.'
  },
  ketua_pelaksana: {
    title: 'Ketua Panitia Pelaksana',
    dept: 'Mahasiswa Fakultas Teknik UNTIDAR',
    dutyDesc: 'Menandatangani pertanggungjawaban teknis kegiatan.'
  },
  ketua_himatif: {
    title: 'Ketua / Pengurus HIMATIF UNTIDAR',
    dept: 'Himpunan Mahasiswa Teknologi Informasi',
    dutyDesc: 'Memberikan paraf persetujuan perwakilan ormawa.'
  },
  wadek: {
    title: 'Pejabat Dekanat Fakultas Teknik UNTIDAR',
    dept: 'Dekanat Fakultas Teknik UNTIDAR',
    dutyDesc: 'Memberikan disposisi dan pengesahan resmi QR Code surat.'
  },
  satpam: {
    title: 'Petugas Keamanan Kampus FT UNTIDAR',
    dept: 'Pos Jaga Keamanan FT UNTIDAR',
    dutyDesc: 'Memeriksa keabsahan izin QR dan membuka akses gedung kuliah.'
  },
  admin: {
    title: 'Administrator Sistem Persuratan FT UNTIDAR',
    dept: 'Subbagian Kemahasiswaan & Akademik FT',
    dutyDesc: 'Mendaftarkan dan mengelola akun resmi pengguna ValidIn.'
  }
};

function requireAdminAuth(req, res) {
  if (!req.authUser) {
    res.status(401).json({
      status: 'error',
      message: 'Sesi Administrator diperlukan. Pendaftaran akun hanya dapat dilakukan oleh Admin ValidIn.'
    });
    return false;
  }
  if (req.authUser.role !== 'admin') {
    res.status(403).json({
      status: 'error',
      message: 'Akses ditolak: Hanya Administrator ValidIn yang berhak mendaftarkan atau mengelola akun.'
    });
    return false;
  }
  return true;
}

function validateAdminUserPayload({ name, npm, idNum, password, email, role, title, dept }) {
  const errors = {};
  const addErr = (field, msg) => {
    if (!errors[field]) errors[field] = [];
    errors[field].push(msg);
  };

  const cleanRole = String(role || 'sekretaris').trim().toLowerCase();
  if (!VALID_ROLES.has(cleanRole)) {
    addErr('role', 'Peran akun tidak valid.');
  }

  const rawName = String(name || '');
  const hasForbiddenControlOrInvisible = /[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF]/.test(rawName);
  const cleanName = rawName.replace(/\s+/g, ' ').trim();
  const latinLettersCount = (cleanName.match(/[A-Za-z\u00C0-\u024F]/g) || []).length;
  if (cleanName.length < 3 || cleanName.length > 100) {
    addErr('name', 'Nama lengkap harus 3–100 karakter.');
  } else if (
    hasForbiddenControlOrInvisible ||
    !/^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .,'-]*[A-Za-z\u00C0-\u024F.]$/.test(cleanName) ||
    latinLettersCount < 3 ||
    /(\.{2,}|,{2,}|-{2,}|'{2,})/.test(cleanName) ||
    /(.)\1{3,}/i.test(cleanName)
  ) {
    addErr(
      'name',
      'Nama lengkap hanya boleh berisi huruf alfabet, spasi, titik, koma, tanda hubung, atau apostrof (tanpa emoji, angka, simbol, atau karakter aneh).'
    );
  }

  const rawIdInput = String(idNum ?? npm ?? '').trim();
  const isStudentRole =
    cleanRole === 'sekretaris' || cleanRole === 'ketua_pelaksana' || cleanRole === 'ketua_himatif';
  const cleanIdNum = (isStudentRole || cleanRole === 'wadek')
    ? rawIdInput.replace(/[\s.\-]/g, '')
    : rawIdInput.replace(/\s+/g, '');
  if (isStudentRole || cleanRole === 'wadek') {
    const idCheck = validateOfficialIdFormat(cleanRole, rawIdInput);
    if (!idCheck.ok) {
      addErr('idNum', idCheck.message);
    }
  } else if (!/^[A-Za-z0-9][A-Za-z0-9._-]{4,31}$/.test(cleanIdNum)) {
    addErr(
      'idNum',
      'NIP / Kode akun resmi harus 5–32 karakter dan hanya boleh berisi huruf, angka, titik, garis bawah, atau tanda hubung.'
    );
  }

  const rawPassword = String(password || '');
  if (rawPassword.length < 6 || rawPassword.length > 64) {
    addErr('password', 'PIN / Kata sandi harus 6–64 karakter.');
  } else if (!/^[A-Za-z0-9!@#$%^&*()_\-+=\[\]{}.:,;?/~]+$/.test(rawPassword)) {
    addErr(
      'password',
      'PIN / Kata sandi hanya boleh memakai huruf ASCII, angka, atau simbol standar keyboard (tanpa spasi, emoji, atau karakter non-ASCII).'
    );
  }

  const defaultDomain = isStudentRole ? 'students.untidar.ac.id' : 'untidar.ac.id';
  const rawEmail = String(email || '').trim();
  const cleanEmail = (rawEmail || `${cleanIdNum.toLowerCase()}@${defaultDomain}`).toLowerCase();
  if (
    rawEmail &&
    (rawEmail.length > 120 || !/^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(rawEmail))
  ) {
    addErr('email', 'Format email tidak valid (gunakan huruf ASCII, angka, dan domain resmi tanpa emoji/spasi).');
  }

  const rawTitle = String(title || '').replace(/\s+/g, ' ').trim();
  if (
    rawTitle &&
    (rawTitle.length > 100 || !/^[A-Za-z0-9\u00C0-\u024F .,()\/&-]+$/.test(rawTitle) || !/[A-Za-z\u00C0-\u024F]/.test(rawTitle))
  ) {
    addErr('title', 'Jabatan spesifik mengandung karakter tidak valid atau melebihi 100 karakter.');
  }

  const rawDept = String(dept || '').replace(/\s+/g, ' ').trim();
  if (
    rawDept &&
    (rawDept.length > 100 || !/^[A-Za-z0-9\u00C0-\u024F .,()\/&-]+$/.test(rawDept) || !/[A-Za-z\u00C0-\u024F]/.test(rawDept))
  ) {
    addErr('dept', 'Nama unit/departemen mengandung karakter tidak valid atau melebihi 100 karakter.');
  }

  const firstMessage = Object.values(errors)[0]?.[0] || '';
  return {
    ok: Object.keys(errors).length === 0,
    errors,
    message: firstMessage,
    cleaned: {
      cleanRole,
      cleanName,
      cleanIdNum,
      cleanPassword: rawPassword,
      cleanEmail,
      cleanTitle: rawTitle,
      cleanDept: rawDept
    }
  };
}

async function handleAdminCreateUser(req, res) {
  if (!requireAdminAuth(req, res)) return;
  const store = await loadStore();
  const validation = validateAdminUserPayload(req.body || {});
  if (!validation.ok) {
    return res.status(422).json({
      status: 'error',
      message: validation.message || 'Data pendaftaran akun tidak valid.',
      errors: validation.errors
    });
  }

  const {
    cleanRole,
    cleanName,
    cleanIdNum,
    cleanPassword,
    cleanEmail,
    cleanTitle,
    cleanDept
  } = validation.cleaned;

  const duplicate = store.users.find(
    (u) =>
      String(u.idNum).toLowerCase() === cleanIdNum.toLowerCase() ||
      String(u.email).toLowerCase() === cleanEmail
  );
  if (duplicate) {
    return res.status(409).json({
      status: 'error',
      message: 'NPM/NIP atau email tersebut sudah terdaftar di sistem.'
    });
  }

  const meta = ROLE_DEFAULT_META[cleanRole];
  const salt = crypto.randomBytes(8).toString('hex');
  const newUser = {
    id: `usr-${Date.now().toString(36)}-${crypto.randomBytes(2).toString('hex')}`,
    role: cleanRole,
    name: cleanName,
    idNum: cleanIdNum,
    title: cleanTitle || meta.title,
    dept: cleanDept || meta.dept,
    dutyDesc: meta.dutyDesc,
    email: cleanEmail,
    createdBy: req.authUser.sub,
    salt,
    passwordHash: hashPassword(cleanPassword, salt)
  };

  store.users.push(newUser);
  await saveStore(store);

  res.status(201).json({
    status: 'success',
    message: `Akun ${cleanName} (${cleanRole}) berhasil didaftarkan oleh Admin.`,
    data: {
      user: stripSensitiveUser(newUser)
    }
  });
}

app.post('/api/v1/auth/register', authenticateIfPresent, asyncHandler(handleAdminCreateUser));
app.post('/api/v1/admin/users', authenticateIfPresent, asyncHandler(handleAdminCreateUser));

app.get('/api/v1/admin/users', authenticateIfPresent, asyncHandler(async (req, res) => {
  if (!requireAdminAuth(req, res)) return;
  const store = await loadStore();
  res.json({
    status: 'success',
    total: store.users.length,
    data: store.users.map(stripSensitiveUser)
  });
}));

app.delete('/api/v1/admin/users/:id', authenticateIfPresent, asyncHandler(async (req, res) => {
  if (!requireAdminAuth(req, res)) return;
  const store = await loadStore();
  if (req.params.id === req.authUser.sub) {
    return res.status(403).json({
      status: 'error',
      message: 'Admin tidak dapat menghapus akun miliknya sendiri yang sedang aktif.'
    });
  }
  const idx = store.users.findIndex((u) => u.id === req.params.id);
  if (idx === -1) {
    return res.status(404).json({ status: 'error', message: 'Akun tidak ditemukan.' });
  }
  const [removed] = store.users.splice(idx, 1);
  await saveStore(store);
  res.json({
    status: 'success',
    message: `Akun ${removed.name} telah dihapus.`,
    data: stripSensitiveUser(removed)
  });
}));

app.get('/api/v1/auth/me', authenticateIfPresent, async (req, res) => {
  const store = await loadStore();
  if (!req.authUser) {
    return res.status(401).json({ status: 'error', message: 'Token sesi belum dikirim.' });
  }
  const user = store.users.find((u) => u.id === req.authUser.sub);
  if (!user) {
    return res.status(404).json({ status: 'error', message: 'Pengguna tidak ditemukan.' });
  }
  res.json({ status: 'success', data: stripSensitiveUser(user) });
});

// Document endpoints
app.get('/api/v1/documents/availability', async (req, res) => {
  const store = await loadStore();
  const locQuery = normalizeScheduleKey(req.query.location || '');
  const dateQuery = normalizeScheduleKey(req.query.eventDate || '');
  const slots = store.docs
    .filter((d) => {
      if (d.status === 'revisi' || d.status === 'perlu_revisi' || d.status === 'ditolak') return false;
      if (!isRoomBookingType(d.type)) return false;
      if (locQuery && !normalizeScheduleKey(d.location).includes(locQuery) && !locQuery.includes(normalizeScheduleKey(d.location))) {
        return false;
      }
      if (dateQuery && normalizeScheduleKey(d.eventDate) !== dateQuery) {
        return false;
      }
      return true;
    })
    .map((d) => ({
      id: d.id,
      regNumber: d.regNumber,
      title: d.title,
      location: d.location,
      eventDate: d.eventDate,
      eventTime: d.eventTime,
      status: d.status
    }));
  res.json({ status: 'success', total: slots.length, data: slots });
});

app.get('/api/v1/documents', async (req, res) => {
  const store = await loadStore();
  const { status, type } = req.query;
  let result = store.docs;
  if (status && status !== 'all') result = result.filter((d) => d.status === status);
  if (type && type !== 'all') result = result.filter((d) => d.type === type);
  res.json({ status: 'success', total: result.length, data: result });
});

app.get('/api/v1/documents/:id', async (req, res) => {
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });
  res.json({ status: 'success', data: doc });
});

app.get('/api/v1/documents/:id/attachment', async (req, res) => {
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  const b64 = doc ? await loadAttachment(req.params.id, store) : null;
  if (!doc || !b64) {
    return res.status(404).json({ status: 'error', message: 'Berkas lampiran PDF tidak tersimpan untuk surat ini.' });
  }
  const buffer = Buffer.from(b64, 'base64');
  const safeName = String(doc.attachmentName || 'surat.pdf').replace(/[^a-zA-Z0-9._-]/g, '_');
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', `inline; filename="${safeName}"`);
  res.send(buffer);
});

app.post('/api/v1/documents', authenticateIfPresent, async (req, res) => {
  if (!requireAuth(req, res)) return;
  const store = await loadStore();
  const dateStr = formatDateID();
  const body = req.body || {};

  if (!['sekretaris', 'ketua_pelaksana'].includes(req.authUser.role)) {
    return res.status(403).json({
      status: 'error',
      message: 'Hanya Sekretaris atau Ketua Pelaksana Panitia yang dapat mengajukan surat baru.'
    });
  }

  const clientRef = String(
    body.client_ref || body.clientRef || req.headers['x-client-ref'] || req.headers['idempotency-key'] || ''
  ).trim();

  if (clientRef) {
    const existing = store.docs.find(
      (d) => (d.clientRef && d.clientRef === clientRef) || (d.client_ref && d.client_ref === clientRef)
    );
    if (existing) {
      return res.status(200).json({
        status: 'success',
        alreadyRecorded: true,
        message: 'Pengajuan sudah tercatat',
        data: existing
      });
    }
  }

  const errors = {};
  const formalErrors = validateFormalLetterFields({
    title: body.title,
    eventName: body.eventName,
    destination: body.destination,
    location: body.location,
    borrowedItems: body.borrowedItems,
    contactName: body.contactName,
    participantName: body.participantName,
    participantNim: body.participantNim
  });
  Object.assign(errors, formalErrors);

  if (body.regNumber !== undefined && String(body.regNumber).trim()) {
    const regCheck = validateOfficialRegNumber(body.regNumber, body.letterDate);
    if (!regCheck.ok) {
      errors.regNumber = [regCheck.message];
    }
  }

  if (!String(body.eventDate || '').trim()) {
    errors.eventDate = ['Hari dan tanggal kegiatan wajib diisi.'];
  } else {
    const chrono = validateScheduleChronology(body.eventDate, body.letterDate);
    if (!chrono.ok) {
      errors.eventDate = [chrono.message];
    }
  }
  if (!String(body.eventTime || '').trim()) {
    errors.eventTime = ['Waktu pelaksanaan kegiatan wajib diisi.'];
  } else {
    const timeCheck = validateStrictTimeRange(body.eventTime);
    if (!timeCheck.ok) {
      errors.eventTime = [timeCheck.message];
    }
  }
  if (!String(body.submitterName || '').trim()) {
    errors.submitterName = ['Nama Ketua Pelaksana wajib diisi.'];
  }

  const reqSecName = String(body.secretaryName || (req.authUser?.role === 'sekretaris' ? req.authUser.name : 'Hanif Abdillah Alatas')).trim();
  const reqSecNim = String(body.secretaryNim || (req.authUser?.role === 'sekretaris' ? req.authUser.idNum : '2420506041')).trim();
  const secBinding = validateOfficialRoleBinding(store.users, 'sekretaris', reqSecName, reqSecNim);
  const secOfficial = secBinding.official;
  if (!secBinding.ok) {
    errors.secretaryName = [secBinding.message];
    errors.secretaryNim = [secBinding.message];
  } else if (
    req.authUser?.role === 'sekretaris' &&
    (normalizeName(secOfficial.name) !== normalizeName(req.authUser.name) ||
      normalizeIdNumber(secOfficial.idNum) !== normalizeIdNumber(req.authUser.idNum))
  ) {
    const secAuthErr = `Gagal Menandatangani: Identitas Sekretaris pada surat (${secOfficial.name} · ${secOfficial.idNum}) tidak sesuai dengan akun aktif Anda (${req.authUser.name} · ${req.authUser.idNum}).`;
    errors.secretaryName = [secAuthErr];
    errors.secretaryNim = [secAuthErr];
  }

  const reqSubName = String(body.submitterName || '').trim();
  const reqSubNim = String(body.submitterNim || '2505060012').trim();
  const subBinding = reqSubName
    ? validateOfficialRoleBinding(store.users, 'ketua_pelaksana', reqSubName, reqSubNim)
    : { ok: false, official: null, message: 'Nama Ketua Pelaksana wajib diisi.' };
  const subOfficial = subBinding.official;
  if (reqSubName && !subBinding.ok) {
    errors.submitterName = [subBinding.message];
    errors.submitterNim = [subBinding.message];
  } else if (
    subOfficial &&
    req.authUser?.role === 'ketua_pelaksana' &&
    (normalizeName(subOfficial.name) !== normalizeName(req.authUser.name) ||
      normalizeIdNumber(subOfficial.idNum) !== normalizeIdNumber(req.authUser.idNum))
  ) {
    const subAuthErr = `Identitas Ketua Pelaksana pada surat (${subOfficial.name} · ${subOfficial.idNum}) tidak sesuai dengan akun aktif Anda (${req.authUser.name} · ${req.authUser.idNum}).`;
    errors.submitterName = [subAuthErr];
    errors.submitterNim = [subAuthErr];
  }

  const defaultKetua = getCanonicalOfficial(store.users, 'ketua_himatif') || { name: 'Naufal Miftakhul Siddiq', idNum: '2440506060' };
  const reqKetuaName = String(body.ketuaName || defaultKetua.name).trim();
  const reqKetuaNim = String(body.ketuaNim || defaultKetua.idNum).trim();
  const ketuaBinding = body.requiresKetua === false
    ? { ok: true, official: defaultKetua }
    : validateOfficialRoleBinding(store.users, 'ketua_himatif', reqKetuaName, reqKetuaNim);
  const ketuaOfficial = ketuaBinding.official;
  if (body.requiresKetua !== false && !ketuaBinding.ok) {
    errors.ketuaName = [ketuaBinding.message];
  }

  const defaultPembina = getCanonicalOfficial(store.users, 'wadek') || { name: 'Dr. Sigit Iswahyudi, S.T., M.T.', idNum: '197510302021211005' };
  const reqPembinaName = String(body.pembinaName || defaultPembina.name).trim();
  const reqPembinaNip = String(body.pembinaNip || defaultPembina.idNum).trim();
  const pembinaBinding = body.requiresPembina === false
    ? { ok: true, official: defaultPembina }
    : validateOfficialRoleBinding(store.users, 'wadek', reqPembinaName, reqPembinaNip);
  const pembinaOfficial = pembinaBinding.official;
  if (body.requiresPembina !== false && !pembinaBinding.ok) {
    errors.pembinaName = [pembinaBinding.message];
  }
  if (!String(body.contactPerson || '').trim() || !isValidWhatsAppE164(body.contactPerson)) {
    errors.contactPerson = ['Nomor WhatsApp wajib 10 sampai 15 digit angka sesuai standar E.164.'];
  }

  const contactPerson = isValidWhatsAppE164(body.contactPerson)
    ? normalizeWhatsAppNumber(body.contactPerson)
    : '';

  const pdfCheck = validatePdfAttachment(body.attachmentBase64, body.attachmentName);
  if (!pdfCheck.ok) {
    errors.attachment = [pdfCheck.message];
  }

  if (Object.keys(errors).length > 0) {
    const firstMsg = Object.values(errors)[0][0];
    return res.status(422).json({
      status: 'error',
      message: firstMsg || 'Periksa kembali isian formulir pengajuan surat.',
      errors
    });
  }

  const suffix = crypto.randomBytes(2).toString('hex').toUpperCase();
  const seq = String(store.docs.length + 1).padStart(3, '0');
  const docId = `DOC-UNTIDAR-${Date.now().toString(36).toUpperCase()}-${suffix}`;
  const docType = body.type || 'Peminjaman Fasilitas / Alat';
  const cleanLocation = body.location || 'Gedung FT 03 Ruang Kelas';
  const cleanEventDate = body.eventDate || 'Menyesuaikan Jadwal';
  const cleanEventTime = body.eventTime || '08.00 - 16.00 WIB';

  if (body.checkConflict !== false) {
    const conflictingDoc = findRoomScheduleConflict(store.docs, {
      id: docId,
      type: docType,
      location: cleanLocation,
      eventDate: cleanEventDate,
      eventTime: cleanEventTime
    });
    if (conflictingDoc) {
      return res.status(409).json({
        status: 'error',
        message: `Jadwal ruangan bentrok dengan pengajuan ${conflictingDoc.regNumber} (${conflictingDoc.eventTime}).`,
        errors: {
          eventTime: [`Slot waktu bentrok dengan surat ${conflictingDoc.regNumber} (${conflictingDoc.eventTime}).`],
          location: [`Ruangan "${conflictingDoc.location}" sudah diajukan pada tanggal tersebut.`]
        }
      });
    }
  }

  const code = String(docType).includes('Kegiatan') ? 'PH' : 'PM';
  const secName = secOfficial ? secOfficial.name : reqSecName;
  const secNim = secOfficial ? secOfficial.idNum : reqSecNim;
  const canonicalSubName = subOfficial ? subOfficial.name : reqSubName;
  const canonicalSubNim = subOfficial ? subOfficial.idNum : reqSubNim;
  const canonicalKetuaName = ketuaOfficial ? ketuaOfficial.name : defaultKetua.name;
  const canonicalKetuaNim = ketuaOfficial ? ketuaOfficial.idNum : defaultKetua.idNum;
  const canonicalPembinaName = pembinaOfficial ? pembinaOfficial.name : defaultPembina.name;
  const canonicalPembinaNip = pembinaOfficial ? pembinaOfficial.idNum : defaultPembina.idNum;

  const refDateInfo = resolveLetterMonthYear(body.letterDate);
  const autoRoman = ROMAN_MONTHS[refDateInfo.month - 1];
  const regNumber = String(body.regNumber || '').trim().replace(/\s*\/\s*/g, '/').replace(/\s+/g, ' ')
    || `${seq}.${suffix.slice(0, 2).toLowerCase()}/E/${code}/HIMATIF/UNTIDAR/${autoRoman}/${refDateInfo.year}`;
  const targetRegKey = normalizeRegNumberKey(regNumber);
  const duplicateReg = store.docs.find(
    (d) => normalizeRegNumberKey(d.regNumber) === targetRegKey
  );
  if (duplicateReg) {
    return res.status(409).json({
      status: 'error',
      message: `Nomor surat "${regNumber}" sudah terdaftar pada pengajuan lain.`,
      errors: { regNumber: [`Nomor surat "${regNumber}" sudah digunakan.`] }
    });
  }

  const nowIso = new Date().toISOString();
  const newDoc = normalizeDocumentSchema({
    id: docId,
    clientRef: clientRef || null,
    regNumber,
    title: body.title || `Surat Permohonan Izin ${cleanLocation}`,
    type: docType,
    eventName: body.eventName || 'Agenda Kegiatan Mahasiswa FT UNTIDAR',
    organization: body.organization || 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: body.destination || 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: cleanLocation,
    borrowedItems: body.borrowedItems || cleanLocation,
    eventDate: cleanEventDate,
    eventTime: cleanEventTime,
    submitterName: canonicalSubName,
    submitterNim: canonicalSubNim,
    secretaryName: secName,
    secretaryNim: secNim,
    ketuaName: canonicalKetuaName,
    ketuaNim: canonicalKetuaNim,
    pembinaName: canonicalPembinaName,
    pembinaNip: canonicalPembinaNip,
    participantName: body.participantName || '',
    participantNim: body.participantNim || '',
    contactPerson,
    contactName: body.contactName || '',
    requiresKetua: body.requiresKetua !== false,
    requiresPembina: body.requiresPembina !== false,
    attachmentName: body.attachmentName || 'surat_permohonan_untidar.pdf',
    attachmentSizeBytes: pdfCheck.buffer ? pdfCheck.buffer.length : (body.attachmentSizeBytes || null),
    hasAttachmentFile: Boolean(pdfCheck.base64),
    ownerId: (secOfficial && secOfficial.id) || req.authUser?.sub || null,
    createdById: req.authUser?.sub || null,
    createdByName: req.authUser?.name || secName || '',
    createdByRole: req.authUser?.role || null,
    status: 'menunggu_pelaksana',
    createdAt: dateStr,
    createdAtIso: nowIso,
    qrToken: body.qrToken || crypto.randomUUID(),
    hashSha256: body.hashSha256 || '',
    dispositionNote: '',
    revisionNotes: '',
    secretaryApproval: { by: secName, npm: secNim, at: dateStr, signedAtIso: nowIso },
    pelaksanaApproval: null,
    ketuaApproval: null,
    pembinaApproval: null
  });

  if (pdfCheck.base64) {
    await saveAttachment(docId, pdfCheck.base64);
  }

  store.docs.unshift(newDoc);
  await saveStore(store);
  res.status(201).json({ status: 'success', message: 'Draf surat berhasil diajukan', data: newDoc });
});

app.put('/api/v1/documents/:id', authenticateIfPresent, async (req, res) => {
  if (!requireAuth(req, res)) return;
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  if (req.authUser.role !== 'sekretaris') {
    return res.status(403).json({
      status: 'error',
      message: 'Hanya Sekretaris Panitia yang berhak merevisi draf surat.'
    });
  }
  const editOwnership = checkSecretaryOwnership(doc, req.authUser, store.users);
  if (!editOwnership.ok) {
    return res.status(403).json({
      status: 'error',
      message: editOwnership.message
    });
  }

  const body = req.body || {};
  if ((doc.status === 'disetujui' || doc.status === 'dicabut' || doc.status === 'menunggu_ketua' || doc.status === 'menunggu_pembina') && body.resetWorkflow !== true) {
    return res.status(403).json({
      status: 'error',
      message: 'Immutability pasca-TTD: Surat yang sedang ditinjau pimpinan, disahkan, atau dicabut terkunci. Gunakan Edit & Reset TTD untuk menyunting dan mengulang pengesahan dari awal.'
    });
  }
  const editFormalErrors = validateFormalLetterFields({
    title: body.title !== undefined ? body.title : doc.title,
    eventName: body.eventName !== undefined ? body.eventName : doc.eventName,
    destination: body.destination !== undefined ? body.destination : doc.destination,
    location: body.location !== undefined ? body.location : doc.location,
    borrowedItems: body.borrowedItems !== undefined ? body.borrowedItems : doc.borrowedItems,
    contactName: body.contactName !== undefined ? body.contactName : doc.contactName,
    participantName: body.participantName !== undefined ? body.participantName : doc.participantName,
    participantNim: body.participantNim !== undefined ? body.participantNim : doc.participantNim
  });
  const firstEditFormalKey = Object.keys(editFormalErrors)[0];
  if (firstEditFormalKey) {
    return res.status(422).json({
      status: 'error',
      message: editFormalErrors[firstEditFormalKey][0],
      errors: editFormalErrors
    });
  }
  if (body.regNumber !== undefined && String(body.regNumber).trim()) {
    const cleanReg = String(body.regNumber).trim().replace(/\s*\/\s*/g, '/').replace(/\s+/g, ' ');
    const editRegCheck = validateOfficialRegNumber(cleanReg, body.letterDate || doc.createdAt);
    if (!editRegCheck.ok) {
      return res.status(422).json({
        status: 'error',
        message: editRegCheck.message,
        errors: { regNumber: [editRegCheck.message] }
      });
    }
    const targetEditRegKey = normalizeRegNumberKey(cleanReg);
    const dupReg = store.docs.find(
      (d) => d.id !== doc.id && normalizeRegNumberKey(d.regNumber) === targetEditRegKey
    );
    if (dupReg) {
      return res.status(409).json({
        status: 'error',
        message: `Nomor surat "${cleanReg}" sudah digunakan oleh pengajuan lain.`,
        errors: { regNumber: [`Nomor surat "${cleanReg}" sudah terdaftar.`] }
      });
    }
    doc.regNumber = cleanReg;
  }
  if (body.eventDate !== undefined) {
    const chronoEdit = validateScheduleChronology(body.eventDate, body.letterDate || doc.createdAt);
    if (!chronoEdit.ok) {
      return res.status(422).json({
        status: 'error',
        message: chronoEdit.message,
        errors: { eventDate: [chronoEdit.message] }
      });
    }
  }
  if (body.eventTime !== undefined) {
    const timeEditCheck = validateStrictTimeRange(body.eventTime);
    if (!timeEditCheck.ok) {
      return res.status(422).json({
        status: 'error',
        message: timeEditCheck.message,
        errors: { eventTime: [timeEditCheck.message] }
      });
    }
  }
  if (body.contactPerson !== undefined && String(body.contactPerson).trim() !== '') {
    if (!isValidWhatsAppE164(body.contactPerson)) {
      return res.status(422).json({
        status: 'error',
        message: 'Nomor WhatsApp harus 10 sampai 15 digit angka sesuai standar E.164',
        errors: {
          contactPerson: ['Nomor WhatsApp harus 10 sampai 15 digit angka sesuai standar E.164.']
        }
      });
    }
    doc.contactPerson = normalizeWhatsAppNumber(body.contactPerson);
  }

  const candidateType = body.type !== undefined ? body.type : doc.type;
  const candidateLoc = body.location !== undefined ? body.location : doc.location;
  const candidateDate = body.eventDate !== undefined ? body.eventDate : doc.eventDate;
  const candidateTime = body.eventTime !== undefined ? body.eventTime : doc.eventTime;
  const conflictDoc = findRoomScheduleConflict(store.docs, {
    id: doc.id,
    type: candidateType,
    location: candidateLoc,
    eventDate: candidateDate,
    eventTime: candidateTime
  });
  if (conflictDoc) {
    return res.status(409).json({
      status: 'error',
      message: `Jadwal ruangan bentrok dengan pengajuan ${conflictDoc.regNumber} (${conflictDoc.eventTime}).`,
      errors: {
        eventTime: [`Slot waktu bentrok dengan surat ${conflictDoc.regNumber} (${conflictDoc.eventTime}).`],
        location: [`Ruangan "${conflictDoc.location}" sudah diajukan pada tanggal tersebut.`]
      }
    });
  }

  // Immutability Pasca-TTD: surat yang sudah diparaf Sekretaris (menunggu_pelaksana) terkunci
  // kecuali pengeditan dilakukan dari status revisi atau dengan konfirmasi resetWorkflow=true
  const hasAnySignature = Boolean(
    doc.secretaryApproval || doc.pelaksanaApproval || doc.ketuaApproval || doc.pembinaApproval
  );
  if (hasAnySignature && doc.status !== 'revisi' && doc.status !== 'perlu_revisi' && body.resetWorkflow !== true) {
    return res.status(403).json({
      status: 'error',
      message: 'Immutability pasca-TTD: Data inti dan PDF surat terkunci setelah ditandatangani. Ulangi alur dari awal (resetWorkflow) jika ingin mengubahnya.'
    });
  }

  if (body.attachmentBase64) {
    const pdfCheck = validatePdfAttachment(body.attachmentBase64, body.attachmentName);
    if (!pdfCheck.ok) {
      return res.status(422).json({
        status: 'error',
        message: pdfCheck.message,
        errors: { attachment: [pdfCheck.message] }
      });
    }
    await saveAttachment(doc.id, pdfCheck.base64);
    doc.attachmentName = body.attachmentName || doc.attachmentName;
    doc.attachmentSizeBytes = pdfCheck.buffer.length;
    doc.hasAttachmentFile = true;
  } else if (body.removeAttachment === true) {
    await deleteAttachment(doc.id, store);
    doc.attachmentName = '';
    doc.attachmentSizeBytes = 0;
    doc.hasAttachmentFile = false;
  }

  const nextSecName = body.secretaryName !== undefined ? String(body.secretaryName).trim() : doc.secretaryName;
  const nextSecNim = body.secretaryNim !== undefined ? String(body.secretaryNim).trim() : doc.secretaryNim;
  if (body.secretaryName !== undefined || body.secretaryNim !== undefined) {
    const secEditBind = validateOfficialRoleBinding(store.users, 'sekretaris', nextSecName, nextSecNim);
    if (!secEditBind.ok) {
      return res.status(422).json({ status: 'error', message: secEditBind.message });
    }
    const secEditOfficial = secEditBind.official;
    if (
      normalizeName(secEditOfficial.name) !== normalizeName(req.authUser.name) ||
      normalizeIdNumber(secEditOfficial.idNum) !== normalizeIdNumber(req.authUser.idNum)
    ) {
      return res.status(422).json({
        status: 'error',
        message: `Identitas Sekretaris (${nextSecName || '-'} · ${nextSecNim || '-'}) tidak cocok dengan akun Sekretaris yang menyusun surat.`
      });
    }
    body.secretaryName = secEditOfficial.name;
    body.secretaryNim = secEditOfficial.idNum;
  }
  if (body.submitterName !== undefined || body.submitterNim !== undefined) {
    const nextSubName = body.submitterName !== undefined ? String(body.submitterName).trim() : doc.submitterName;
    const nextSubNim = body.submitterNim !== undefined ? String(body.submitterNim).trim() : doc.submitterNim;
    const subEditBind = validateOfficialRoleBinding(store.users, 'ketua_pelaksana', nextSubName, nextSubNim);
    if (!subEditBind.ok) {
      return res.status(422).json({ status: 'error', message: subEditBind.message });
    }
    body.submitterName = subEditBind.official.name;
    body.submitterNim = subEditBind.official.idNum;
  }

  for (const k of [
    'title',
    'location',
    'eventName',
    'eventDate',
    'eventTime',
    'type',
    'borrowedItems',
    'destination',
    'submitterName',
    'submitterNim',
    'secretaryName',
    'secretaryNim',
    'participantName',
    'participantNim',
    'contactName'
  ]) {
    if (body[k] !== undefined) doc[k] = body[k];
  }
  if (typeof body.requiresKetua === 'boolean') {
    doc.requiresKetua = body.requiresKetua;
  }
  if (typeof body.requiresPembina === 'boolean') {
    doc.requiresPembina = body.requiresPembina;
  }
  if (body.resetWorkflow === true) {
    doc.status = 'menunggu_sekretaris';
    doc.revisionNotes = '';
    doc.secretaryApproval = null;
    doc.pelaksanaApproval = null;
    doc.ketuaApproval = null;
    doc.pembinaApproval = null;
    doc.dispositionNote = '';
    doc.revokedReason = '';
    doc.revokedBy = '';
    doc.revokedRole = '';
    doc.revokedAt = '';
    doc.revokedAtIso = null;
    doc.hashSha256 = '';
    doc.qrToken = crypto.randomUUID();
  } else if (doc.status === 'revisi' || doc.status === 'perlu_revisi') {
    doc.status = 'menunggu_pelaksana';
    doc.revisionNotes = '';
    doc.pelaksanaApproval = null;
    doc.ketuaApproval = null;
    doc.pembinaApproval = null;
    doc.dispositionNote = '';
    doc.hashSha256 = '';
    doc.secretaryApproval = {
      by: req.authUser?.name || doc.secretaryName || 'Sekretaris Panitia',
      npm: req.authUser?.idNum || doc.secretaryNim || '-',
      at: `${formatDateID()} (Revisi)`,
      signedAtIso: new Date().toISOString()
    };
  }
  await saveStore(store);
  res.json({ status: 'success', message: 'Dokumen berhasil diperbarui', data: doc });
});

function computeDocumentCanonicalHashV1(doc, signerId) {
  const legacyPayload = [
    doc.id,
    doc.regNumber,
    doc.title,
    doc.eventName,
    doc.location,
    doc.eventDate,
    doc.eventTime,
    doc.submitterNim || '',
    doc.dispositionNote || '',
    signerId || ''
  ].join('|');
  return crypto.createHash('sha256').update(legacyPayload).digest('hex');
}

function computeDocumentCanonicalHash(doc, signerId) {
  const canonicalPayload = [
    doc.id || '',
    doc.regNumber || '',
    doc.type || '',
    doc.title || '',
    doc.eventName || '',
    doc.location || '',
    doc.borrowedItems || '',
    doc.eventDate || '',
    doc.eventTime || '',
    doc.submitterNim || '',
    doc.participantName || '',
    doc.participantNim || '',
    doc.dispositionNote || '',
    doc.qrToken || '',
    signerId || ''
  ].join('|');
  return crypto.createHash('sha256').update(canonicalPayload).digest('hex');
}

app.post('/api/v1/documents/:id/approve', authenticateIfPresent, async (req, res) => {
  if (!requireAuth(req, res)) return;
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  if (doc.status === 'disetujui') {
    return res.status(409).json({
      status: 'error',
      message: 'Surat yang telah disahkan tidak dapat diproses ulang.'
    });
  }
  if (doc.status === 'dicabut') {
    return res.status(409).json({
      status: 'error',
      message: 'Surat yang izinnya telah dicabut tidak dapat disahkan ulang.'
    });
  }
  if (doc.status === 'revisi' || doc.status === 'perlu_revisi') {
    return res.status(409).json({
      status: 'error',
      message: 'Surat sedang menunggu perbaikan revisi dari Sekretaris sebelum dapat disetujui.'
    });
  }

  const getApproveContentGuardError = () => {
    const calGuard = validateStrictCalendarDate(doc.eventDate);
    if (!calGuard.ok) return `Pengesahan ditolak: ${calGuard.message}`;
    const timeGuard = validateStrictTimeRange(doc.eventTime);
    if (!timeGuard.ok) return `Pengesahan ditolak: ${timeGuard.message}`;
    if (doc.regNumber && doc.regNumber !== '-') {
      const regGuard = validateOfficialRegNumber(doc.regNumber, doc.createdAt);
      if (!regGuard.ok) return `Pengesahan ditolak: ${regGuard.message}`;
    }
    const textGuardErrors = validateFormalLetterFields({
      title: doc.title,
      eventName: doc.eventName,
      destination: doc.destination,
      location: doc.location,
      borrowedItems: doc.borrowedItems,
      contactName: doc.contactName,
      participantName: doc.participantName,
      participantNim: doc.participantNim
    });
    const firstKey = Object.keys(textGuardErrors)[0];
    if (firstKey) return `Pengesahan ditolak: ${textGuardErrors[firstKey][0]}`;
    return null;
  };

  const { dispositionNote } = req.body || {};
  const effectiveRole = req.authUser.role;
  const dateStr = formatDateID();
  const signedAtIso = new Date().toISOString();
  const signerName = req.authUser.name;
  const signerId = req.authUser.idNum;

  if (effectiveRole === 'sekretaris') {
    if (doc.status !== 'menunggu_sekretaris' || doc.secretaryApproval) {
      return res.status(409).json({
        status: 'error',
        message: 'Tahap Paraf Sekretaris sudah selesai atau surat telah berpindah ke tahap berikutnya.'
      });
    }
    if (doc.ownerId && doc.ownerId !== req.authUser.sub) {
      return res.status(403).json({
        status: 'error',
        message: 'Anda tidak berhak memaraf draf surat milik panitia lain.'
      });
    }
    const secIdCheck = assertExactSignerIdentity(doc, req.authUser, 'sekretaris', store.users);
    if (!secIdCheck.ok) {
      return res.status(403).json({
        status: 'error',
        message: secIdCheck.message
      });
    }
    const guardErr = getApproveContentGuardError();
    if (guardErr) return res.status(422).json({ status: 'error', message: guardErr });
    doc.secretaryApproval = {
      by: signerName,
      npm: signerId,
      at: dateStr,
      signedAtIso
    };
    doc.status = 'menunggu_pelaksana';
  } else if (effectiveRole === 'ketua_pelaksana') {
    if (!doc.secretaryApproval) {
      return res.status(409).json({ status: 'error', message: 'Surat belum diparaf Sekretaris Panitia.' });
    }
    if (doc.status !== 'menunggu_pelaksana' || doc.pelaksanaApproval) {
      return res.status(409).json({
        status: 'error',
        message: 'Surat bukan berada pada tahap tanda tangan Ketua Pelaksana atau sudah ditandatangani.'
      });
    }
    const pelIdCheck = assertExactSignerIdentity(doc, req.authUser, 'ketua_pelaksana', store.users);
    if (!pelIdCheck.ok) {
      return res.status(403).json({
        status: 'error',
        message: pelIdCheck.message
      });
    }
    const guardErr = getApproveContentGuardError();
    if (guardErr) return res.status(422).json({ status: 'error', message: guardErr });
    const pelId = signerId;
    doc.pelaksanaApproval = {
      by: signerName,
      npm: pelId,
      at: dateStr,
      signedAtIso
    };
    if (doc.requiresKetua === false && doc.requiresPembina === false) {
      doc.qrToken = doc.qrToken || crypto.randomUUID();
      doc.hashVersion = 2;
      doc.hashSha256 = computeDocumentCanonicalHash(doc, pelId);
      doc.status = 'disetujui';
    } else if (doc.requiresKetua === false) {
      doc.status = 'menunggu_pembina';
    } else {
      doc.status = 'menunggu_ketua';
    }
  } else if (effectiveRole === 'ketua_himatif') {
    if (doc.requiresKetua === false) {
      return res.status(400).json({
        status: 'error',
        message: 'Surat ini tidak menggunakan penandatangan Ketua HIMATIF.'
      });
    }
    if (!doc.pelaksanaApproval) {
      return res.status(409).json({ status: 'error', message: 'Surat belum ditandatangani Ketua Pelaksana.' });
    }
    if (doc.status !== 'menunggu_ketua' || doc.ketuaApproval) {
      return res.status(409).json({
        status: 'error',
        message: 'Surat bukan berada pada tahap persetujuan Ketua HIMATIF atau sudah ditandatangani.'
      });
    }
    const ketuaIdCheck = assertExactSignerIdentity(doc, req.authUser, 'ketua_himatif', store.users);
    if (!ketuaIdCheck.ok) {
      return res.status(403).json({
        status: 'error',
        message: ketuaIdCheck.message
      });
    }
    const guardErr = getApproveContentGuardError();
    if (guardErr) return res.status(422).json({ status: 'error', message: guardErr });
    const ketuaId = signerId;
    doc.ketuaApproval = {
      by: signerName,
      npm: ketuaId,
      role: 'Ketua HIMATIF UNTIDAR',
      at: dateStr,
      signedAtIso
    };
    if (doc.requiresPembina === false) {
      doc.qrToken = doc.qrToken || crypto.randomUUID();
      doc.hashVersion = 2;
      doc.hashSha256 = computeDocumentCanonicalHash(doc, ketuaId);
      doc.status = 'disetujui';
    } else {
      doc.status = 'menunggu_pembina';
    }
  } else if (effectiveRole === 'wadek') {
    if (doc.requiresPembina === false) {
      return res.status(400).json({
        status: 'error',
        message: 'Surat ini tidak menggunakan penandatangan Wakil Dekan I FT.'
      });
    }
    if (doc.requiresKetua !== false && !doc.ketuaApproval) {
      return res.status(409).json({ status: 'error', message: 'Surat belum disetujui Ketua HIMATIF.' });
    }
    if (doc.requiresKetua === false && !doc.pelaksanaApproval) {
      return res.status(409).json({ status: 'error', message: 'Surat belum ditandatangani Ketua Pelaksana.' });
    }
    if (doc.status !== 'menunggu_pembina' || doc.pembinaApproval) {
      return res.status(409).json({
        status: 'error',
        message: 'Surat bukan berada pada tahap disposisi Wakil Dekan FT atau sudah disahkan.'
      });
    }
    const wadekIdCheck = assertExactSignerIdentity(doc, req.authUser, 'wadek', store.users);
    if (!wadekIdCheck.ok) {
      return res.status(403).json({
        status: 'error',
        message: wadekIdCheck.message
      });
    }
    const guardErr = getApproveContentGuardError();
    if (guardErr) return res.status(422).json({ status: 'error', message: guardErr });
    if (dispositionNote !== undefined && String(dispositionNote).trim() !== '') {
      const dispCharCheck = validateCleanFormalText(dispositionNote, { allowNewlines: true });
      if (!dispCharCheck.ok) {
        return res.status(422).json({
          status: 'error',
          message: `Catatan disposisi ${dispCharCheck.message}`,
          errors: { dispositionNote: [`Catatan disposisi ${dispCharCheck.message}`] }
        });
      }
    }
    const nip = signerId;
    doc.pembinaApproval = {
      by: signerName,
      nip,
      role: 'Wakil Dekan Bidang Akademik dan Kemahasiswaan Fakultas Teknik',
      at: dateStr,
      signedAtIso
    };
    doc.dispositionNote =
      dispositionNote && String(dispositionNote).trim()
        ? String(dispositionNote).trim()
        : 'ACC: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.';
    doc.qrToken = doc.qrToken || crypto.randomUUID();
    doc.hashVersion = 2;
    doc.hashSha256 = computeDocumentCanonicalHash(doc, nip);
    doc.status = 'disetujui';
  } else {
    return res.status(403).json({
      status: 'error',
      message: `Peran ${effectiveRole} tidak memiliki wewenang pengesahan surat.`
    });
  }

  if (doc.status === 'disetujui') {
    recordAuditLog(store, {
      statusLabel: 'ISSUED',
      title: `Pengesahan & Penerbitan QR ${doc.regNumber || doc.id}`,
      message: `${doc.title || doc.eventName} disahkan oleh ${signerName || effectiveRole}.`
    });
  }

  await saveStore(store);
  res.json({ status: 'success', message: `Status surat berhasil diperbarui ke: ${doc.status}`, data: doc });
});

app.post('/api/v1/documents/:id/reject', authenticateIfPresent, async (req, res) => {
  if (!requireAuth(req, res)) return;
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const { reason } = req.body || {};
  const effectiveRole = req.authUser.role;

  if (!['ketua_pelaksana', 'ketua_himatif', 'wadek'].includes(effectiveRole)) {
    return res.status(403).json({
      status: 'error',
      message: 'Hanya peninjau (Ketua Pelaksana, Ketua HIMATIF, atau Wadek FT) yang dapat mengembalikan revisi.'
    });
  }
  const rejectIdCheck = assertExactSignerIdentity(doc, req.authUser, effectiveRole);
  if (!rejectIdCheck.ok) {
    return res.status(403).json({
      status: 'error',
      message: rejectIdCheck.message
    });
  }
  if (doc.status === 'disetujui' || doc.status === 'dicabut') {
    return res.status(403).json({
      status: 'error',
      message: 'Surat yang sudah disahkan atau dicabut tidak dapat dikembalikan untuk revisi.'
    });
  }
  if (doc.status === 'revisi' || doc.status === 'perlu_revisi') {
    return res.status(409).json({
      status: 'error',
      message: 'Surat sudah berstatus menunggu perbaikan revisi dari Sekretaris.'
    });
  }
  const rejectStageMap = {
    ketua_pelaksana: 'menunggu_pelaksana',
    ketua_himatif: 'menunggu_ketua',
    wadek: 'menunggu_pembina'
  };
  if (doc.status !== rejectStageMap[effectiveRole]) {
    return res.status(409).json({
      status: 'error',
      message: `Tahap surat saat ini ("${doc.status}") tidak berada pada wewenang peninjauan akun ${effectiveRole}.`
    });
  }

  if (reason !== undefined && String(reason).trim() !== '') {
    const revCharCheck = validateCleanFormalText(reason, { allowNewlines: true });
    if (!revCharCheck.ok) {
      return res.status(422).json({
        status: 'error',
        message: `Catatan revisi ${revCharCheck.message}`,
        errors: { reason: [`Catatan revisi ${revCharCheck.message}`] }
      });
    }
  }
  const rejectDateStr = formatDateID();
  const rejectIso = new Date().toISOString();
  doc.status = 'revisi';
  doc.revisionNotes = reason && String(reason).trim()
    ? String(reason).trim()
    : `Perlu perbaikan draf berdasarkan evaluasi ${effectiveRole}.`;
  // Reset tanda tangan berjenjang pasca-Sekretaris agar stempel lama tidak tampil aktif saat revisi
  doc.pelaksanaApproval = null;
  doc.ketuaApproval = null;
  doc.pembinaApproval = null;
  doc.dispositionNote = '';
  doc.hashSha256 = '';
  doc.lastRejectedBy = req.authUser.name || effectiveRole;
  doc.lastRejectedRole = effectiveRole;
  doc.lastRejectedAt = rejectDateStr;
  doc.lastRejectedAtIso = rejectIso;
  await saveStore(store);
  res.json({ status: 'success', message: 'Surat telah dikembalikan untuk revisi', data: doc });
});

function recordAuditLog(store, { statusLabel, title, message }) {
  if (!store || !Array.isArray(store.securityLogs)) return;
  store.securityLogs.unshift({
    id: `LOG-${Date.now().toString(36).toUpperCase()}-${crypto.randomBytes(2).toString('hex').toUpperCase()}`,
    timestamp: new Date().toISOString(),
    timestampWib: formatDateID(),
    status: statusLabel || 'INFO',
    title: title || 'Aktivitas Sistem ValidIn',
    message: message || ''
  });
  if (store.securityLogs.length > 200) {
    store.securityLogs.length = 200;
  }
}

app.post('/api/v1/documents/:id/revoke', authenticateIfPresent, async (req, res) => {
  if (!requireAuth(req, res)) return;
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const role = req.authUser.role;
  const canRevoke =
    role === 'wadek' ||
    role === 'admin' ||
    (role === 'ketua_himatif' && doc.requiresPembina === false);
  if (!canRevoke) {
    return res.status(403).json({
      status: 'error',
      message: 'Hanya Pejabat Pengesah (Wadek FT / Ketua HIMATIF penanda tangan akhir) atau Admin yang berhak mencabut izin QR.'
    });
  }
  if (doc.status !== 'disetujui') {
    return res.status(409).json({
      status: 'error',
      message: 'Hanya surat berstatus disahkan (QR aktif) yang dapat dicabut izinnya.'
    });
  }
  const cleanReason = String((req.body && req.body.reason) || '').trim();
  const revokeCharCheck = validateCleanFormalText(cleanReason, { allowNewlines: true });
  if (!revokeCharCheck.ok) {
    return res.status(422).json({
      status: 'error',
      message: `Alasan pencabutan ${revokeCharCheck.message}`,
      errors: { reason: [`Alasan pencabutan ${revokeCharCheck.message}`] }
    });
  }
  if (cleanReason.length < 5) {
    return res.status(422).json({
      status: 'error',
      message: 'Alasan pembatalan/pencabutan QR wajib diisi minimal 5 karakter.',
      errors: { reason: ['Alasan pencabutan wajib diisi minimal 5 karakter.'] }
    });
  }

  doc.status = 'dicabut';
  doc.revokedReason = cleanReason;
  doc.revokedBy = req.authUser.name || role;
  doc.revokedRole = role;
  doc.revokedAt = formatDateID();
  doc.revokedAtIso = new Date().toISOString();
  recordAuditLog(store, {
    statusLabel: 'REVOKED',
    title: `Pencabutan Izin QR: ${doc.regNumber}`,
    message: `Izin & QR dicabut oleh ${doc.revokedBy} (${role}). Alasan: ${cleanReason}`
  });
  await saveStore(store);
  res.json({ status: 'success', message: 'Izin kegiatan dan QR Code berhasil dicabut.', data: doc });
});

app.delete('/api/v1/documents/:id', authenticateIfPresent, async (req, res) => {
  if (!requireAuth(req, res)) return;
  const store = await loadStore();
  const idx = store.docs.findIndex((d) => d.id === req.params.id);
  if (idx === -1) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const doc = store.docs[idx];
  const delOwnership = checkDocumentCreatorOwnership(doc, req.authUser, store.users);
  if (!delOwnership.ok) {
    return res.status(403).json({
      status: 'error',
      message: delOwnership.message
    });
  }

  const [deleted] = store.docs.splice(idx, 1);
  await deleteAttachment(deleted.id, store);
  recordAuditLog(store, {
    statusLabel: 'DELETED',
    title: `Penghapusan Draf ${deleted.regNumber || deleted.id}`,
    message: `${deleted.title || deleted.eventName} dihapus oleh ${req.authUser.name || req.authUser.role}.`
  });
  await saveStore(store);
  res.json({ status: 'success', message: 'Dokumen berhasil dihapus', data: { id: deleted.id } });
});

// Security scan logs endpoints
app.get('/api/v1/security-logs', async (req, res) => {
  const store = await loadStore();
  res.json({ status: 'success', total: store.securityLogs.length, data: store.securityLogs });
});

app.post('/api/v1/security-logs', authenticateIfPresent, async (req, res) => {
  if (!requireAuth(req, res)) return;
  const store = await loadStore();
  if (req.authUser.role !== 'satpam') {
    return res.status(403).json({
      status: 'error',
      message: 'Hanya Petugas Keamanan (Satpam) yang dapat mencatat log penyerahan kunci.'
    });
  }

  const body = req.body || {};
  if (!body.docId || !body.title) {
    return res.status(400).json({ status: 'error', message: 'Data dokumen wajib disertakan dalam log.' });
  }

  const entry = {
    docId: String(body.docId),
    title: String(body.title),
    room: String(body.room || '-'),
    scannedAt: new Date().toISOString(),
    isApproved: Boolean(body.isApproved),
    officerName: `${req.authUser.name} (Satpam FT)`,
    actionTaken: String(body.actionTaken || 'Kunci Ruang Diserahkan & Izin Diverifikasi')
  };

  store.securityLogs.unshift(entry);
  if (store.securityLogs.length > 200) {
    store.securityLogs = store.securityLogs.slice(0, 200);
  }
  await saveStore(store);
  res.status(201).json({ status: 'success', data: entry });
});

// Notary & Verification endpoints
app.post('/api/v1/notary/sign', authenticateIfPresent, (req, res) => {
  if (!requireAuth(req, res)) return;
  const { documentId, signerRole, payloadText } = req.body || {};
  if (!documentId || !signerRole) {
    return res.status(422).json({
      status: 'error',
      message: 'documentId dan signerRole wajib diisi.'
    });
  }
  const hash = crypto.createHash('sha256').update(payloadText || String(documentId) + Date.now()).digest('hex');
  res.json({
    status: 'success',
    data: {
      documentId,
      signerRole,
      hashSha256: hash,
      qrToken: crypto.randomUUID(),
      stampedAt: new Date().toISOString(),
      notarySeal: 'DEKANAT_FT_UNTIDAR_VALIDATED'
    }
  });
});

const verifyAttempts = new Map();
const VERIFY_WINDOW_MS = 60 * 1000;
const VERIFY_MAX_ATTEMPTS = 30;

function maskPrivatePhone(val) {
  const s = String(val || '').trim();
  if (!s) return '-';
  if (s.length <= 6) return '*'.repeat(s.length);
  return `${s.slice(0, 5)}${'*'.repeat(Math.max(3, s.length - 8))}${s.slice(-3)}`;
}

function resolveOptionalBearerUser(req, store) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) return null;
  const rawToken = header.slice(7).trim();
  return verifyAuthToken(rawToken, store) || null;
}

app.get('/api/v1/verification/:token', async (req, res) => {
  const ipKey = String(req.headers['x-forwarded-for'] || req.socket?.remoteAddress || 'local').split(',')[0].trim();
  const nowMs = Date.now();
  if (verifyAttempts.size > 500) {
    for (const [k, v] of verifyAttempts.entries()) {
      if (nowMs >= v.resetAt) verifyAttempts.delete(k);
    }
  }
  const rateEntry = verifyAttempts.get(ipKey);
  if (rateEntry && nowMs < rateEntry.resetAt && rateEntry.count >= VERIFY_MAX_ATTEMPTS) {
    const retryAfter = Math.max(1, Math.ceil((rateEntry.resetAt - nowMs) / 1000));
    res.setHeader('Retry-After', String(retryAfter));
    return res.status(429).json({
      status: 'error',
      message: 'Terlalu banyak percobaan verifikasi QR dari perangkat ini. Coba lagi sebentar.',
      retryAfter
    });
  }
  if (!rateEntry || nowMs >= rateEntry.resetAt) {
    verifyAttempts.set(ipKey, { count: 1, resetAt: nowMs + VERIFY_WINDOW_MS });
  } else {
    rateEntry.count += 1;
  }

  const store = await loadStore();
  const isAuthenticatedOfficer = Boolean(resolveOptionalBearerUser(req, store));
  const start = Date.now();
  let token = (req.params.token || '').trim();
  if (token.includes('token=')) {
    try {
      token = decodeURIComponent(token.split('token=').pop().split('&')[0]).trim();
    } catch (_) {
      token = token.split('token=').pop().split('&')[0].trim();
    }
  }
  const cleanLower = token.toLowerCase();
  const matched = store.docs.find((d) => {
    const byCryptoToken =
      (d.qrToken || '').toLowerCase() === cleanLower ||
      (d.hashSha256 || '').toLowerCase() === cleanLower;
    if (byCryptoToken) return true;
    // Hanya petugas terautentikasi yang dapat mencari memakai nomor registrasi berurutan (anti-enumerasi)
    if (isAuthenticatedOfficer) {
      return (d.regNumber || '').toLowerCase() === cleanLower;
    }
    return false;
  });
  if (!matched) {
    return res.status(404).json({
      status: 'invalid',
      message: 'Token QR tidak valid atau tidak terdaftar pada sistem pengesahan ValidIn FT UNTIDAR.',
      latencyMs: Date.now() - start
    });
  }
  if (matched.status === 'dicabut') {
    return res.status(410).json({
      status: 'revoked',
      isValid: false,
      message: `Izin kegiatan & QR Code ini TELAH DICABUT (${matched.revokedAt || '-'})${matched.revokedReason ? `: ${matched.revokedReason}` : '.'}`,
      revokedAt: matched.revokedAt || '',
      revokedReason: matched.revokedReason || '',
      latencyMs: Date.now() - start
    });
  }
  if (matched.status !== 'disetujui') {
    return res.status(404).json({
      status: isAuthenticatedOfficer ? 'pending' : 'invalid',
      message: isAuthenticatedOfficer
        ? `Surat "${matched.regNumber}" masih berstatus "${matched.status}" dan belum disahkan.`
        : 'Token QR tidak valid atau surat belum memperoleh pengesahan resmi.',
      latencyMs: Date.now() - start
    });
  }

  // Verify SHA-256 document integrity strictly for every approved document
  const doc = matched;
  if (!doc.hashSha256) {
    return res.status(409).json({
      status: 'tampered',
      message: 'Integritas dokumen gagal diverifikasi: sidik jari SHA-256 pengesahan tidak ditemukan.',
      latencyMs: Date.now() - start
    });
  }
  const finalSignerId =
    (doc.pembinaApproval && doc.pembinaApproval.nip) ||
    (doc.ketuaApproval && doc.ketuaApproval.npm) ||
    (doc.pelaksanaApproval && doc.pelaksanaApproval.npm) ||
    '';
  const expectedV2Hash = computeDocumentCanonicalHash(doc, finalSignerId);
  const storedHashLower = String(doc.hashSha256).toLowerCase();
  const isLegacyUnmodifiedSeed =
    doc.id === 'DOC-UNTIDAR-026A' &&
    storedHashLower === '4d830fba98e104928bfa102934ec784910293847561928374650192837461524' &&
    expectedV2Hash === DEFAULT_DOCS[0].hashSha256;
  const expectedHash =
    doc.hashVersion === 2
      ? expectedV2Hash
      : computeDocumentCanonicalHashV1(doc, finalSignerId);
  const hashMatches = isLegacyUnmodifiedSeed || storedHashLower === String(expectedHash).toLowerCase();
  if (!hashMatches) {
    return res.status(409).json({
      status: 'tampered',
      message: 'Integritas dokumen gagal diverifikasi: isi surat telah berubah setelah pengesahan.',
      latencyMs: Date.now() - start
    });
  }
  const integrityVerified = true;

  const eventEndCal = parseIndonesianEventEnd(doc.eventDate);
  const todayWibCal = getWibCalendarToday();
  const isExpired = Boolean(eventEndCal && compareCalDates(eventEndCal, todayWibCal) < 0);
  const eventEndDateIso = eventEndCal
    ? `${eventEndCal.year}-${String(eventEndCal.month).padStart(2, '0')}-${String(eventEndCal.day).padStart(2, '0')}`
    : null;

  res.json({
    status: 'verified',
    data: {
      isValid: true,
      isExpired,
      eventEndDateIso,
      integrityVerified,
      id: doc.id,
      token: doc.qrToken,
      regNumber: doc.regNumber,
      title: doc.title,
      eventName: doc.eventName,
      location: doc.location,
      eventDate: doc.eventDate,
      eventTime: doc.eventTime,
      submitterName: `${doc.submitterName} (Ketua Pelaksana)`,
      submitterNim: doc.submitterNim || '-',
      contactPerson: isAuthenticatedOfficer ? (doc.contactPerson || '-') : maskPrivatePhone(doc.contactPerson),
      privacyMasked: !isAuthenticatedOfficer,
      verifiedBy: doc.requiresPembina !== false
        ? `${doc.pembinaApproval?.by || 'Dr. Sigit Iswahyudi, S.T., M.T.'} (Wakil Dekan I FT UNTIDAR)`
        : (doc.requiresKetua !== false
            ? `${doc.ketuaApproval?.by || doc.ketuaName || 'Naufal Miftakhul Siddiq'} (Ketua HIMATIF UNTIDAR)`
            : `${doc.pelaksanaApproval?.by || doc.submitterName} (Ketua Pelaksana)`),
      dispositionNote: doc.dispositionNote,
      sha256Digest: doc.hashSha256
    },
    latencyMs: Date.now() - start
  });
});

// Centralized 404 & JSON Error Handler (prevents HTML / stack-trace leakage)
app.use('/api', (req, res) => {
  res.status(404).json({
    status: 'error',
    message: 'Endpoint API tidak ditemukan.'
  });
});

app.use((err, req, res, next) => {
  if (err && err.type === 'entity.parse.failed') {
    return res.status(400).json({
      status: 'error',
      message: 'Format body JSON tidak valid.'
    });
  }
  res.status(500).json({
    status: 'error',
    message: 'Terjadi kesalahan internal pada server.'
  });
});

module.exports = app;
