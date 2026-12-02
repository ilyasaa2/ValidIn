const express = require('express');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const app = express();
app.use(express.json({ limit: '8mb' }));

// CORS middleware for Vercel / Mobile Flutter / Browser clients
app.use((req, res, next) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
  res.setHeader(
    'Access-Control-Allow-Headers',
    'Authorization, Content-Type, Accept, Origin, X-Requested-With, X-Client-Type'
  );
  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  next();
});

const TMP_STORE_PATH = path.join('/tmp', 'validin_vercel_store_v2.json');
const LEGACY_TMP_PATH = path.join('/tmp', 'validin_vercel_docs_v1.json');
const AUTH_SECRET = process.env.VALIDIN_AUTH_SECRET || 'validin-untidar-ft-2026-hmac-secret';
const TOKEN_TTL_MS = 7 * 24 * 60 * 60 * 1000;
const MAX_PDF_BYTES = 5 * 1024 * 1024;

function getKvConfig() {
  const url = process.env.KV_REST_API_URL || process.env.UPSTASH_REDIS_REST_URL;
  const token = process.env.KV_REST_API_TOKEN || process.env.UPSTASH_REDIS_REST_TOKEN;
  if (url && token) {
    return { url: url.replace(/\/$/, ''), token };
  }
  return null;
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
  }
];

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
    hashSha256: '4d830fba98e104928bfa102934ec784910293847561928374650192837461524',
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

function createDefaultStore() {
  return {
    docs: JSON.parse(JSON.stringify(DEFAULT_DOCS)),
    users: JSON.parse(JSON.stringify(DEFAULT_USERS)),
    securityLogs: JSON.parse(JSON.stringify(DEFAULT_LOGS)),
    attachments: {}
  };
}

async function kvGet(key) {
  const kv = getKvConfig();
  if (!kv) return null;
  const res = await fetch(`${kv.url}/get/${encodeURIComponent(key)}`, {
    headers: { Authorization: `Bearer ${kv.token}` }
  });
  if (!res.ok) return null;
  const body = await res.json();
  if (!body || body.result == null) return null;
  return typeof body.result === 'string' ? JSON.parse(body.result) : body.result;
}

async function kvSet(key, value) {
  const kv = getKvConfig();
  if (!kv) return false;
  const res = await fetch(`${kv.url}/set/${encodeURIComponent(key)}`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${kv.token}`,
      'Content-Type': 'application/json'
    },
    body: JSON.stringify(JSON.stringify(value))
  });
  return res.ok;
}

async function loadStore() {
  if (memoryStore) return memoryStore;

  const kv = getKvConfig();
  if (kv) {
    try {
      const remote = await kvGet('validin:store:v2');
      if (remote && Array.isArray(remote.docs)) {
        memoryStore = {
          docs: remote.docs,
          users: Array.isArray(remote.users) && remote.users.length ? remote.users : JSON.parse(JSON.stringify(DEFAULT_USERS)),
          securityLogs: Array.isArray(remote.securityLogs) ? remote.securityLogs : JSON.parse(JSON.stringify(DEFAULT_LOGS)),
          attachments: remote.attachments && typeof remote.attachments === 'object' ? remote.attachments : {}
        };
        return memoryStore;
      }
    } catch (_) {}
  }

  try {
    if (fs.existsSync(TMP_STORE_PATH)) {
      const parsed = JSON.parse(fs.readFileSync(TMP_STORE_PATH, 'utf8'));
      if (parsed && Array.isArray(parsed.docs)) {
        memoryStore = {
          docs: parsed.docs,
          users: Array.isArray(parsed.users) && parsed.users.length ? parsed.users : JSON.parse(JSON.stringify(DEFAULT_USERS)),
          securityLogs: Array.isArray(parsed.securityLogs) ? parsed.securityLogs : JSON.parse(JSON.stringify(DEFAULT_LOGS)),
          attachments: parsed.attachments && typeof parsed.attachments === 'object' ? parsed.attachments : {}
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
  try {
    fs.writeFileSync(TMP_STORE_PATH, JSON.stringify(store), 'utf8');
  } catch (_) {}
  try {
    await kvSet('validin:store:v2', store);
  } catch (_) {}
}

function signAuthToken(user) {
  const payload = {
    sub: user.id,
    role: user.role,
    name: user.name,
    idNum: user.idNum,
    email: user.email,
    exp: Date.now() + TOKEN_TTL_MS
  };
  const encoded = Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url');
  const sig = crypto.createHmac('sha256', AUTH_SECRET).update(encoded).digest('base64url');
  return `${encoded}.${sig}`;
}

function verifyAuthToken(token) {
  if (!token || typeof token !== 'string' || !token.includes('.')) return null;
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

function authenticateIfPresent(req, res, next) {
  const header = req.headers.authorization || '';
  if (header.startsWith('Bearer ')) {
    const rawToken = header.slice(7).trim();
    const verified = verifyAuthToken(rawToken);
    if (!verified) {
      return res.status(401).json({
        status: 'error',
        message: 'Sesi login tidak valid atau telah kedaluwarsa. Silakan masuk ulang.'
      });
    }
    req.authUser = verified;
  } else if (req.headers['x-client-type'] === 'mobile') {
    return res.status(401).json({
      status: 'error',
      message: 'Silakan login terlebih dahulu sebelum melakukan aksi ini.'
    });
  }
  next();
}

function formatDateID() {
  const now = new Date();
  const months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  return `${now.getDate()} ${months[now.getMonth()]} ${now.getFullYear()}`;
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
  const cleanB64 = base64Str.includes(',') ? base64Str.split(',').pop() : base64Str;
  const buffer = Buffer.from(cleanB64, 'base64');
  if (buffer.length === 0) {
    return { ok: false, message: 'Berkas PDF kosong atau rusak.' };
  }
  if (buffer.length > MAX_PDF_BYTES) {
    return { ok: false, message: 'Ukuran berkas PDF melebihi batas maksimal 5 MB.' };
  }
  const headerStr = buffer.subarray(0, 5).toString('ascii');
  if (headerStr !== '%PDF-' && !String(fileName || '').toLowerCase().endsWith('.pdf')) {
    return { ok: false, message: 'Lampiran harus berupa dokumen PDF yang valid.' };
  }
  return { ok: true, buffer, base64: cleanB64 };
}

// Health check
app.get(['/health', '/api/v1/health'], async (req, res) => {
  const store = await loadStore();
  res.json({
    status: 'healthy',
    system: 'ValidIn Vercel Serverless API',
    version: '2.0.0',
    storageMode: getKvConfig() ? 'vercel-kv' : 'ephemeral-tmp',
    documentsCount: store.docs.length
  });
});

// Auth endpoints
app.post('/api/v1/auth/login', async (req, res) => {
  const store = await loadStore();
  const { identifier, password } = req.body || {};

  if (!identifier || !password) {
    return res.status(400).json({
      status: 'error',
      message: 'NPM/NIP/Email dan kata sandi wajib diisi.'
    });
  }

  const key = String(identifier).trim().toLowerCase();
  const user = store.users.find(
    (u) =>
      String(u.idNum).toLowerCase() === key ||
      String(u.email).toLowerCase() === key
  );

  if (!user || !verifyPassword(password, user.passwordHash, user.salt)) {
    return res.status(401).json({
      status: 'error',
      message: 'NPM/NIP/Email atau PIN/Kata sandi tidak cocok.'
    });
  }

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

app.post('/api/v1/auth/register', async (req, res) => {
  const store = await loadStore();
  const { name, npm, password, email, role } = req.body || {};

  const cleanName = String(name || '').trim();
  const cleanNpm = String(npm || '').replace(/\D/g, '');
  const cleanPassword = String(password || '');
  const requestedRole = role === 'ketua_pelaksana' ? 'ketua_pelaksana' : 'sekretaris';

  if (role && role !== 'sekretaris' && role !== 'ketua_pelaksana') {
    return res.status(403).json({
      status: 'error',
      message: 'Pendaftaran mandiri hanya dibuka untuk akun Mahasiswa/Panitia. Akun Pejabat dan Satpam diterbitkan oleh administrator kampus.'
    });
  }
  if (cleanName.length < 3) {
    return res.status(400).json({ status: 'error', message: 'Nama lengkap minimal 3 karakter.' });
  }
  if (!/^[0-9]{10}$/.test(cleanNpm)) {
    return res.status(400).json({ status: 'error', message: 'NPM mahasiswa harus terdiri dari tepat 10 digit angka.' });
  }
  if (cleanPassword.length < 6) {
    return res.status(400).json({ status: 'error', message: 'PIN/Kata sandi minimal 6 karakter.' });
  }

  const cleanEmail = String(email || `${cleanNpm}@students.untidar.ac.id`).trim().toLowerCase();
  const duplicate = store.users.find(
    (u) => String(u.idNum).toLowerCase() === cleanNpm || String(u.email).toLowerCase() === cleanEmail
  );
  if (duplicate) {
    return res.status(409).json({
      status: 'error',
      message: 'NPM atau email tersebut sudah terdaftar. Silakan langsung masuk.'
    });
  }

  const salt = crypto.randomBytes(8).toString('hex');
  const newUser = {
    id: `usr-${Date.now().toString(36)}-${crypto.randomBytes(2).toString('hex')}`,
    role: requestedRole,
    name: cleanName,
    idNum: cleanNpm,
    title: requestedRole === 'ketua_pelaksana' ? 'Ketua Panitia Pelaksana' : 'Sekretaris Panitia Kegiatan',
    dept: 'Mahasiswa Fakultas Teknik UNTIDAR',
    dutyDesc:
      requestedRole === 'ketua_pelaksana'
        ? 'Menandatangani pertanggungjawaban teknis kegiatan.'
        : 'Membuat dan mengunggah surat permohonan resmi.',
    email: cleanEmail,
    salt,
    passwordHash: hashPassword(cleanPassword, salt)
  };

  store.users.push(newUser);
  await saveStore(store);

  const token = signAuthToken(newUser);
  res.status(201).json({
    status: 'success',
    message: 'Akun mahasiswa berhasil didaftarkan.',
    data: {
      user: stripSensitiveUser(newUser),
      token,
      expiresIn: '7d'
    }
  });
});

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
  const b64 = store.attachments[req.params.id];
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
  const store = await loadStore();
  const dateStr = formatDateID();
  const body = req.body || {};

  if (req.authUser && !['sekretaris', 'ketua_pelaksana'].includes(req.authUser.role)) {
    return res.status(403).json({
      status: 'error',
      message: 'Hanya Sekretaris atau Ketua Pelaksana Panitia yang dapat mengajukan surat baru.'
    });
  }

  let contactPerson = '6285184709553';
  if (body.contactPerson !== undefined && String(body.contactPerson).trim() !== '') {
    if (!isValidWhatsAppE164(body.contactPerson)) {
      return res.status(400).json({
        status: 'error',
        message: 'Nomor WhatsApp harus 10 sampai 15 digit angka sesuai standar E.164'
      });
    }
    contactPerson = normalizeWhatsAppNumber(body.contactPerson);
  }

  const pdfCheck = validatePdfAttachment(body.attachmentBase64, body.attachmentName);
  if (!pdfCheck.ok) {
    return res.status(400).json({ status: 'error', message: pdfCheck.message });
  }

  const suffix = crypto.randomBytes(2).toString('hex').toUpperCase();
  const seq = String(store.docs.length + 1).padStart(3, '0');
  const docId = body.id || `DOC-UNTIDAR-${Date.now().toString(36).toUpperCase()}-${suffix}`;
  const code = String(body.type || '').includes('Kegiatan') ? 'PH' : 'PM';
  const secName = body.secretaryName || req.authUser?.name || 'Hanif Abdillah Alatas';
  const secNim = body.secretaryNim || req.authUser?.idNum || '2420506041';

  const newDoc = {
    id: docId,
    regNumber: body.regNumber || `${seq}.${suffix}/E/${code}/HIMATIF/UNTIDAR/${new Date().getFullYear()}`,
    title: body.title || `Surat Permohonan Izin ${body.location || 'Fasilitas Kampus'}`,
    type: body.type || 'Peminjaman Fasilitas / Alat',
    eventName: body.eventName || 'Agenda Kegiatan Mahasiswa FT UNTIDAR',
    organization: body.organization || 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: body.destination || 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: body.location || 'Gedung FT 03 Ruang Kelas',
    borrowedItems: body.borrowedItems || body.location || 'Gedung FT 03 Ruang Kelas',
    eventDate: body.eventDate || 'Menyesuaikan Jadwal',
    eventTime: body.eventTime || '08.00 - 16.00 WIB',
    submitterName: body.submitterName || 'Emannuel Henji Pratama Putra',
    submitterNim: body.submitterNim || '2505060012',
    secretaryName: secName,
    secretaryNim: secNim,
    ketuaName: body.ketuaName || 'Naufal Miftakhul Siddiq',
    ketuaNim: body.ketuaNim || '2440506060',
    participantName: body.participantName || '',
    participantNim: body.participantNim || '',
    contactPerson,
    contactName: body.contactName || '',
    requiresKetua: body.requiresKetua !== false,
    requiresPembina: body.requiresPembina !== false,
    attachmentName: body.attachmentName || 'surat_permohonan_untidar.pdf',
    attachmentSizeBytes: pdfCheck.buffer ? pdfCheck.buffer.length : (body.attachmentSizeBytes || null),
    hasAttachmentFile: Boolean(pdfCheck.base64),
    ownerId: req.authUser?.sub || null,
    status: 'menunggu_pelaksana',
    createdAt: dateStr,
    qrToken: body.qrToken || crypto.randomUUID(),
    hashSha256: body.hashSha256 || '',
    dispositionNote: '',
    revisionNotes: '',
    secretaryApproval: body.secretaryApproval || { by: secName, npm: secNim, at: dateStr },
    pelaksanaApproval: null,
    ketuaApproval: null,
    pembinaApproval: null
  };

  if (pdfCheck.base64) {
    store.attachments[docId] = pdfCheck.base64;
  }

  store.docs.unshift(newDoc);
  await saveStore(store);
  res.status(201).json({ status: 'success', message: 'Draf surat berhasil diajukan', data: newDoc });
});

app.put('/api/v1/documents/:id', authenticateIfPresent, async (req, res) => {
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  if (req.authUser && req.authUser.role !== 'sekretaris') {
    return res.status(403).json({
      status: 'error',
      message: 'Hanya Sekretaris Panitia yang berhak merevisi draf surat.'
    });
  }
  if (doc.status === 'disetujui') {
    return res.status(403).json({
      status: 'error',
      message: 'Surat yang sudah disahkan Wakil Dekan tidak dapat diubah lagi.'
    });
  }

  const body = req.body || {};
  if (body.contactPerson !== undefined && String(body.contactPerson).trim() !== '') {
    if (!isValidWhatsAppE164(body.contactPerson)) {
      return res.status(400).json({
        status: 'error',
        message: 'Nomor WhatsApp harus 10 sampai 15 digit angka sesuai standar E.164'
      });
    }
    doc.contactPerson = normalizeWhatsAppNumber(body.contactPerson);
  }

  if (body.attachmentBase64) {
    const pdfCheck = validatePdfAttachment(body.attachmentBase64, body.attachmentName);
    if (!pdfCheck.ok) {
      return res.status(400).json({ status: 'error', message: pdfCheck.message });
    }
    store.attachments[doc.id] = pdfCheck.base64;
    doc.attachmentName = body.attachmentName || doc.attachmentName;
    doc.attachmentSizeBytes = pdfCheck.buffer.length;
    doc.hasAttachmentFile = true;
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
  if (doc.status === 'revisi' || doc.status === 'perlu_revisi') {
    doc.status = 'menunggu_pelaksana';
    doc.revisionNotes = '';
    doc.pelaksanaApproval = null;
    doc.ketuaApproval = null;
    doc.pembinaApproval = null;
    doc.dispositionNote = '';
    doc.secretaryApproval = {
      by: req.authUser?.name || doc.secretaryName || 'Sekretaris Panitia',
      npm: req.authUser?.idNum || doc.secretaryNim || '-',
      at: `${formatDateID()} (Revisi)`
    };
  }
  await saveStore(store);
  res.json({ status: 'success', message: 'Dokumen berhasil diperbarui', data: doc });
});

app.post('/api/v1/documents/:id/approve', authenticateIfPresent, async (req, res) => {
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const { role: bodyRole, dispositionNote, signerName: bodySignerName, signerId: bodySignerId } = req.body || {};
  const effectiveRole = req.authUser ? req.authUser.role : bodyRole;
  const dateStr = formatDateID();
  const signerName = req.authUser?.name || bodySignerName;
  const signerId = req.authUser?.idNum || bodySignerId;

  if (effectiveRole === 'sekretaris') {
    doc.secretaryApproval = {
      by: signerName || doc.secretaryName || 'Hanif Abdillah Alatas',
      npm: signerId || doc.secretaryNim || '2420506041',
      at: dateStr
    };
    doc.status = 'menunggu_pelaksana';
  } else if (effectiveRole === 'ketua_pelaksana') {
    if (req.authUser && !doc.secretaryApproval) {
      return res.status(409).json({ status: 'error', message: 'Surat belum diparaf Sekretaris Panitia.' });
    }
    const pelId = signerId || doc.submitterNim || '2505060012';
    doc.pelaksanaApproval = {
      by: signerName || doc.submitterName || 'Emannuel Henji Pratama Putra',
      npm: pelId,
      at: dateStr
    };
    if (doc.requiresKetua === false && doc.requiresPembina === false) {
      doc.qrToken = doc.qrToken || crypto.randomUUID();
      doc.hashSha256 = crypto
        .createHash('sha256')
        .update(`${doc.id}-${doc.regNumber}-${pelId}-${Date.now()}`)
        .digest('hex');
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
    if (req.authUser && !doc.pelaksanaApproval) {
      return res.status(409).json({ status: 'error', message: 'Surat belum ditandatangani Ketua Pelaksana.' });
    }
    const ketuaId = signerId || doc.ketuaNim || '2440506060';
    doc.ketuaApproval = {
      by: signerName || doc.ketuaName || 'Naufal Miftakhul Siddiq',
      npm: ketuaId,
      role: 'Ketua HIMATIF UNTIDAR',
      at: dateStr
    };
    if (doc.requiresPembina === false) {
      doc.qrToken = doc.qrToken || crypto.randomUUID();
      doc.hashSha256 = crypto
        .createHash('sha256')
        .update(`${doc.id}-${doc.regNumber}-${ketuaId}-${Date.now()}`)
        .digest('hex');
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
    if (req.authUser && doc.requiresKetua !== false && !doc.ketuaApproval) {
      return res.status(409).json({ status: 'error', message: 'Surat belum disetujui Ketua HIMATIF.' });
    }
    if (req.authUser && doc.requiresKetua === false && !doc.pelaksanaApproval) {
      return res.status(409).json({ status: 'error', message: 'Surat belum ditandatangani Ketua Pelaksana.' });
    }
    const nip = signerId || '197510302021211005';
    doc.pembinaApproval = {
      by: signerName || 'Dr. Sigit Iswahyudi, S.T., M.T.',
      nip,
      role: 'Wakil Dekan Bidang Akademik dan Kemahasiswaan Fakultas Teknik',
      at: dateStr
    };
    doc.dispositionNote =
      dispositionNote && String(dispositionNote).trim()
        ? String(dispositionNote).trim()
        : 'ACC: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.';
    doc.qrToken = doc.qrToken || crypto.randomUUID();
    doc.hashSha256 = crypto
      .createHash('sha256')
      .update(`${doc.id}-${doc.regNumber}-${nip}-${Date.now()}`)
      .digest('hex');
    doc.status = 'disetujui';
  } else {
    return res.status(403).json({
      status: 'error',
      message: `Peran ${effectiveRole} tidak memiliki wewenang pengesahan surat.`
    });
  }

  await saveStore(store);
  res.json({ status: 'success', message: `Status surat berhasil diperbarui ke: ${doc.status}`, data: doc });
});

app.post('/api/v1/documents/:id/reject', authenticateIfPresent, async (req, res) => {
  const store = await loadStore();
  const doc = store.docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const { role: bodyRole, reason } = req.body || {};
  const effectiveRole = req.authUser ? req.authUser.role : bodyRole;

  if (req.authUser && !['ketua_pelaksana', 'ketua_himatif', 'wadek'].includes(effectiveRole)) {
    return res.status(403).json({
      status: 'error',
      message: 'Hanya peninjau (Ketua Pelaksana, Ketua HIMATIF, atau Wadek FT) yang dapat mengembalikan revisi.'
    });
  }
  if (doc.status === 'disetujui') {
    return res.status(403).json({
      status: 'error',
      message: 'Surat yang sudah disahkan Wakil Dekan tidak dapat dikembalikan untuk revisi.'
    });
  }

  doc.status = 'revisi';
  doc.revisionNotes = reason || `Perlu perbaikan draf berdasarkan evaluasi ${effectiveRole}.`;
  await saveStore(store);
  res.json({ status: 'success', message: 'Surat telah dikembalikan untuk revisi', data: doc });
});

app.delete('/api/v1/documents/:id', authenticateIfPresent, async (req, res) => {
  const store = await loadStore();
  const idx = store.docs.findIndex((d) => d.id === req.params.id);
  if (idx === -1) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const doc = store.docs[idx];
  if (req.authUser) {
    if (!['sekretaris', 'ketua_pelaksana'].includes(req.authUser.role)) {
      return res.status(403).json({ status: 'error', message: 'Anda tidak memiliki izin menghapus berkas surat.' });
    }
    if (doc.status === 'disetujui') {
      return res.status(403).json({
        status: 'error',
        message: 'Berkas yang telah disahkan Wakil Dekan bersifat arsip resmi dan tidak boleh dihapus.'
      });
    }
  }

  const [deleted] = store.docs.splice(idx, 1);
  delete store.attachments[deleted.id];
  await saveStore(store);
  res.json({ status: 'success', message: 'Dokumen berhasil dihapus', data: { id: deleted.id } });
});

// Security scan logs endpoints
app.get('/api/v1/security-logs', async (req, res) => {
  const store = await loadStore();
  res.json({ status: 'success', total: store.securityLogs.length, data: store.securityLogs });
});

app.post('/api/v1/security-logs', authenticateIfPresent, async (req, res) => {
  const store = await loadStore();
  if (req.authUser && req.authUser.role !== 'satpam') {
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
    officerName: req.authUser ? `${req.authUser.name} (Satpam FT)` : String(body.officerName || 'Petugas Satpam FT'),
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
  const { documentId, signerRole, payloadText } = req.body || {};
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

app.get('/api/v1/verification/:token', async (req, res) => {
  const store = await loadStore();
  const start = Date.now();
  let token = (req.params.token || '').trim();
  if (token.includes('token=')) {
    token = token.split('token=').pop().split('&')[0];
  }
  const cleanLower = token.toLowerCase();
  const doc = store.docs.find(
    (d) =>
      d.status === 'disetujui' &&
      ((d.qrToken || '').toLowerCase() === cleanLower ||
        (d.regNumber || '').toLowerCase() === cleanLower ||
        (d.hashSha256 || '').toLowerCase() === cleanLower)
  );
  if (!doc) {
    return res.status(404).json({
      status: 'invalid',
      message: 'Token QR tidak terdaftar atau surat belum disahkan oleh Wakil Dekan.',
      latencyMs: Date.now() - start
    });
  }
  res.json({
    status: 'verified',
    data: {
      isValid: true,
      id: doc.id,
      token: doc.qrToken,
      regNumber: doc.regNumber,
      title: doc.title,
      location: doc.location,
      eventDate: doc.eventDate,
      eventTime: doc.eventTime,
      submitterName: `${doc.submitterName} (Ketua Pelaksana)`,
      contactPerson: doc.contactPerson,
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

module.exports = app;
