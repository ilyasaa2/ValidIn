const express = require('express');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const app = express();
app.use(express.json());

// CORS middleware for Vercel / Mobile Flutter / Browser clients
app.use((req, res, next) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type, Accept, Origin, X-Requested-With');
  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  next();
});

const TMP_STORE_PATH = path.join('/tmp', 'validin_vercel_docs_v1.json');

const USERS = [
  {
    id: 'usr-1',
    role: 'sekretaris',
    name: 'Hanif Abdillah Alatas',
    idNum: 'NPM. 2420506041',
    title: 'Sekretaris Panitia DigitalWave 2026',
    email: 'hanif.abdillah@students.untidar.ac.id'
  },
  {
    id: 'usr-2',
    role: 'ketua_pelaksana',
    name: 'Emannuel Henji Pratama Putra',
    idNum: 'NPM. 2505060012',
    title: 'Ketua Panitia Pelaksana',
    email: 'emannuel.henji@students.untidar.ac.id'
  },
  {
    id: 'usr-3',
    role: 'ketua_himatif',
    name: 'Naufal Miftakhul Siddiq',
    idNum: 'NPM. 2440506060',
    title: 'Ketua Umum HIMATIF UNTIDAR',
    email: 'naufal.miftakhul@students.untidar.ac.id'
  },
  {
    id: 'usr-4',
    role: 'wadek',
    name: 'Dr. Sigit Iswahyudi, S.T., M.T.',
    idNum: 'NIP. 197510302021211005',
    title: 'Wakil Dekan Bidang Akademik & Kemahasiswaan FT UNTIDAR',
    email: 'sigit.iswahyudi@untidar.ac.id'
  },
  {
    id: 'usr-5',
    role: 'satpam',
    name: 'Sutrisno',
    idNum: 'SAT-UNTIDAR-09',
    title: 'Petugas Keamanan Kampus FT UNTIDAR',
    email: 'keamanan.ft@untidar.ac.id'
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
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    attachmentName: 'surat_permohonan_digitalwave_2026.pdf',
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
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    attachmentName: 'surat_peminjaman_sound_ft.pdf',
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

let memoryDocs = null;

function readDocs() {
  if (memoryDocs) return memoryDocs;
  try {
    if (fs.existsSync(TMP_STORE_PATH)) {
      const parsed = JSON.parse(fs.readFileSync(TMP_STORE_PATH, 'utf8'));
      if (Array.isArray(parsed) && parsed.length > 0) {
        memoryDocs = parsed;
        return memoryDocs;
      }
    }
  } catch (_) {}
  memoryDocs = JSON.parse(JSON.stringify(DEFAULT_DOCS));
  return memoryDocs;
}

function writeDocs(docs) {
  memoryDocs = docs;
  try {
    fs.writeFileSync(TMP_STORE_PATH, JSON.stringify(docs, null, 2), 'utf8');
  } catch (_) {}
}

function formatDateID() {
  const now = new Date();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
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

// Health check
app.get(['/health', '/api/v1/health'], (req, res) => {
  res.json({ status: 'healthy', system: 'ValidIn Vercel Serverless API', version: '1.0.0' });
});

// Auth endpoints
app.post('/api/v1/auth/login', (req, res) => {
  const { role } = req.body || {};
  const user = USERS.find((u) => u.role === role) || USERS[0];
  res.json({
    status: 'success',
    data: {
      user,
      token: `token_untidar_${user.role}_${Date.now()}`,
      expiresIn: '24h'
    }
  });
});

app.get('/api/v1/auth/me', (req, res) => {
  const authHeader = req.headers.authorization || '';
  const user = USERS.find((u) => authHeader.includes(u.role)) || USERS[0];
  res.json({ status: 'success', data: user });
});

// Document endpoints
app.get('/api/v1/documents', (req, res) => {
  const { status, type } = req.query;
  let result = readDocs();
  if (status && status !== 'all') result = result.filter((d) => d.status === status);
  if (type && type !== 'all') result = result.filter((d) => d.type === type);
  res.json({ status: 'success', total: result.length, data: result });
});

app.get('/api/v1/documents/:id', (req, res) => {
  const doc = readDocs().find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });
  res.json({ status: 'success', data: doc });
});

app.post('/api/v1/documents', (req, res) => {
  const docs = readDocs();
  const dateStr = formatDateID();
  const body = req.body || {};

  let contactPerson = '6285184709553';
  if (body.contactPerson !== undefined && String(body.contactPerson).trim() !== '') {
    if (!isValidWhatsAppE164(body.contactPerson)) {
      return res.status(400).json({
        status: 'error',
        message: 'Nomor WhatsApp harus 10–15 digit angka sesuai standar E.164'
      });
    }
    contactPerson = normalizeWhatsAppNumber(body.contactPerson);
  }

  const newDoc = {
    id: body.id || `DOC-UNTIDAR-${Date.now()}`,
    regNumber: body.regNumber || `${Math.floor(100 + Math.random() * 900)}/E/PM/HIMATIF/UNTIDAR/X/2026`,
    title: body.title || `Surat Permohonan Izin ${body.location || 'Fasilitas Kampus'}`,
    type: body.type || 'Peminjaman Fasilitas Kampus',
    eventName: body.eventName || 'Agenda Kegiatan Mahasiswa FT UNTIDAR',
    organization: body.organization || 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: body.destination || 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: body.location || 'Gedung FT 03 Ruang Kelas',
    borrowedItems: body.borrowedItems || body.location || 'Gedung FT 03 Ruang Kelas',
    eventDate: body.eventDate || 'Menyesuaikan Jadwal',
    eventTime: body.eventTime || '08.00 - 16.00 WIB',
    submitterName: body.submitterName || 'Emannuel Henji Pratama Putra',
    submitterNim: body.submitterNim || '2505060012',
    secretaryName: body.secretaryName || 'Hanif Abdillah Alatas',
    secretaryNim: body.secretaryNim || '2420506041',
    contactPerson,
    attachmentName: body.attachmentName || 'surat_permohonan_digitalwave_2026.pdf',
    status: 'menunggu_pelaksana',
    createdAt: dateStr,
    qrToken: body.qrToken || crypto.randomUUID(),
    hashSha256: body.hashSha256 || '',
    dispositionNote: '',
    revisionNotes: '',
    secretaryApproval: body.secretaryApproval || { by: 'Hanif Abdillah Alatas', npm: '2420506041', at: dateStr },
    pelaksanaApproval: null,
    ketuaApproval: null,
    pembinaApproval: null
  };
  docs.unshift(newDoc);
  writeDocs(docs);
  res.status(201).json({ status: 'success', message: 'Draf surat berhasil diajukan', data: newDoc });
});

app.put('/api/v1/documents/:id', (req, res) => {
  const docs = readDocs();
  const doc = docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const body = req.body || {};
  if (body.contactPerson !== undefined && String(body.contactPerson).trim() !== '') {
    if (!isValidWhatsAppE164(body.contactPerson)) {
      return res.status(400).json({
        status: 'error',
        message: 'Nomor WhatsApp harus 10–15 digit angka sesuai standar E.164'
      });
    }
    doc.contactPerson = normalizeWhatsAppNumber(body.contactPerson);
  }
  for (const k of ['title', 'location', 'eventName', 'eventDate', 'eventTime', 'type']) {
    if (body[k]) doc[k] = body[k];
  }
  if (doc.status === 'revisi') {
    doc.status = 'menunggu_pelaksana';
    doc.revisionNotes = '';
    doc.pelaksanaApproval = null;
    doc.ketuaApproval = null;
    doc.pembinaApproval = null;
    doc.dispositionNote = '';
  }
  writeDocs(docs);
  res.json({ status: 'success', message: 'Dokumen berhasil diperbarui', data: doc });
});

app.post('/api/v1/documents/:id/approve', (req, res) => {
  const docs = readDocs();
  const doc = docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const { role, dispositionNote } = req.body || {};
  const dateStr = formatDateID();

  if (role === 'sekretaris') {
    doc.secretaryApproval = { by: 'Hanif Abdillah Alatas', npm: '2420506041', at: dateStr };
    doc.status = 'menunggu_pelaksana';
  } else if (role === 'ketua_pelaksana') {
    doc.pelaksanaApproval = { by: 'Emannuel Henji Pratama Putra', npm: '2505060012', at: dateStr };
    doc.status = 'menunggu_ketua';
  } else if (role === 'ketua_himatif') {
    doc.ketuaApproval = { by: 'Naufal Miftakhul Siddiq', npm: '2440506060', role: 'Ketua HIMATIF UNTIDAR', at: dateStr };
    doc.status = 'menunggu_pembina';
  } else if (role === 'wadek') {
    doc.pembinaApproval = {
      by: 'Dr. Sigit Iswahyudi, S.T., M.T.',
      nip: '197510302021211005',
      role: 'Wakil Dekan Bidang Akademik dan Kemahasiswaan Fakultas Teknik',
      at: dateStr
    };
    doc.dispositionNote =
      dispositionNote ||
      'ACC: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.';
    doc.qrToken = doc.qrToken || crypto.randomUUID();
    doc.hashSha256 = crypto
      .createHash('sha256')
      .update(`${doc.id}-${doc.regNumber}-${doc.pembinaApproval.nip}-${Date.now()}`)
      .digest('hex');
    doc.status = 'disetujui';
  } else {
    return res.status(400).json({ status: 'error', message: `Peran ${role} tidak valid untuk pengesahan` });
  }

  writeDocs(docs);
  res.json({ status: 'success', message: `Status surat berhasil diperbarui ke: ${doc.status}`, data: doc });
});

app.post('/api/v1/documents/:id/reject', (req, res) => {
  const docs = readDocs();
  const doc = docs.find((d) => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const { role, reason } = req.body || {};
  doc.status = 'revisi';
  doc.revisionNotes = reason || `Perlu perbaikan draf berdasarkan evaluasi ${role}.`;
  writeDocs(docs);
  res.json({ status: 'success', message: 'Surat telah dikembalikan untuk revisi', data: doc });
});

app.delete('/api/v1/documents/:id', (req, res) => {
  const docs = readDocs();
  const idx = docs.findIndex((d) => d.id === req.params.id);
  if (idx === -1) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });
  const [deleted] = docs.splice(idx, 1);
  writeDocs(docs);
  res.json({ status: 'success', message: 'Dokumen berhasil dihapus', data: { id: deleted.id } });
});

// Notary & Verification endpoints
app.post('/api/v1/notary/sign', (req, res) => {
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

app.get('/api/v1/verification/:token', (req, res) => {
  const start = Date.now();
  const token = (req.params.token || '').trim().toLowerCase();
  const doc = readDocs().find(
    (d) =>
      d.status === 'disetujui' &&
      ((d.qrToken || '').toLowerCase() === token ||
        (d.regNumber || '').toLowerCase() === token ||
        (d.hashSha256 || '').toLowerCase() === token)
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
      verifiedBy: 'Dr. Sigit Iswahyudi, S.T., M.T. (Wakil Dekan I FT UNTIDAR)',
      dispositionNote: doc.dispositionNote,
      sha256Digest: doc.hashSha256
    },
    latencyMs: Date.now() - start
  });
});

module.exports = app;
