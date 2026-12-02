const express = require('express');
const crypto = require('crypto');
const http = require('http');
const fs = require('fs');
const path = require('path');
const app = express();
app.use(express.json());

const PORT = process.env.PORT || 8002;
const VERIFICATION_SVC_URL = process.env.VERIFICATION_SVC_URL || 'http://localhost:8004';
const STORE_PATH = path.join(__dirname, 'documents.store.json');

const DEFAULT_DOCS = [
  {
    id: 'DOC-UNTIDAR-026A',
    regNumber: '026.a/E/PM/HIMATIF/UNTIDAR/IX/2026',
    title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
    type: 'Peminjaman Tempat / Gedung',
    eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
    organization: 'HIMATIF Fakultas Teknik UNTIDAR',
    location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    eventDate: 'Minggu dan Sabtu, 27 September & 3 Oktober 2026',
    eventTime: '06.00 - 16.00 WIB',
    submitterName: 'Emannuel Henji Pratama Putra',
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    status: 'disetujui',
    qrToken: '7e4b2d19-8663-4871-9f93-c4083a48e89f',
    hashSha256: '4d830fba98e104928bfa102934ec784910293847561928374650192837461524',
    dispositionNote: 'ACC dt 23/9/26: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.',
    revisionNotes: '',
    secretaryApproval: { by: 'Hanif Abdillah Alatas', npm: '2420506041', at: '9 Sep 2026' },
    pelaksanaApproval: { by: 'Emannuel Henji Pratama Putra', npm: '2505060012', at: '9 Sep 2026' },
    ketuaApproval: { by: 'Naufal Miftakhul Siddiq', npm: '2440506060', at: '10 Sep 2026' },
    pembinaApproval: { by: 'Dr. Sigit Iswahyudi, S.T., M.T.', nip: '197510302021211005', at: '23 Sep 2026' }
  },
  {
    id: 'DOC-UNTIDAR-026B',
    regNumber: '026.b/E/PM/HIMATIF/UNTIDAR/IX/2026',
    title: 'Surat Permohonan Peminjaman Sound dan 2 Buah Mikrofon',
    type: 'Peminjaman Fasilitas / Alat',
    eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
    organization: 'HIMATIF Fakultas Teknik UNTIDAR',
    location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    eventDate: 'Minggu dan Sabtu, 27 September & 3 Oktober 2026',
    eventTime: '06.00 - 16.00 WIB',
    submitterName: 'Emannuel Henji Pratama Putra',
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    status: 'menunggu_pembina',
    qrToken: '3c71a99b-f722-4882-a901-b208941bc391',
    hashSha256: 'a12bc4439df68903e1074a9840291dfce847291048201fa849204bca091834ef',
    dispositionNote: '',
    revisionNotes: '',
    secretaryApproval: { by: 'Hanif Abdillah Alatas', npm: '2420506041', at: '18 Sep 2026' },
    pelaksanaApproval: { by: 'Emannuel Henji Pratama Putra', npm: '2505060012', at: '18 Sep 2026' },
    ketuaApproval: { by: 'Naufal Miftakhul Siddiq', npm: '2440506060', at: '19 Sep 2026' },
    pembinaApproval: null
  }
];

function loadDocuments() {
  try {
    if (fs.existsSync(STORE_PATH)) {
      const parsed = JSON.parse(fs.readFileSync(STORE_PATH, 'utf8'));
      if (Array.isArray(parsed) && parsed.length > 0) return parsed;
    }
  } catch (_) {}
  return JSON.parse(JSON.stringify(DEFAULT_DOCS));
}

function saveDocuments() {
  try {
    fs.writeFileSync(STORE_PATH, JSON.stringify(documents, null, 2), 'utf8');
  } catch (_) {}
}

let documents = loadDocuments();

// Helper to register token to verification service (async fire-and-forget or best-effort)
function notifyVerificationService(tokenData) {
  try {
    const url = new URL(`${VERIFICATION_SVC_URL}/api/v1/verification/register`);
    const payload = JSON.stringify(tokenData);
    const req = http.request(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(payload)
      },
      timeout: 1500
    }, (res) => {
      // response consumed
      res.resume();
    });
    req.on('error', () => {}); // ignore network errors during standalone testing
    req.write(payload);
    req.end();
  } catch (_) {}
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
app.get('/health', (req, res) => res.json({ status: 'healthy', service: 'document-service' }));

// Get all documents (optional query by status)
app.get('/api/v1/documents', (req, res) => {
  const { status, type } = req.query;
  let result = documents;
  if (status && status !== 'all') {
    result = result.filter(d => d.status === status);
  }
  if (type && type !== 'all') {
    result = result.filter(d => d.type === type);
  }
  res.json({ status: 'success', total: result.length, data: result });
});

// Get document by ID
app.get('/api/v1/documents/:id', (req, res) => {
  const doc = documents.find(d => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });
  res.json({ status: 'success', data: doc });
});

// Submit new document (Sekretaris Panitia)
app.post('/api/v1/documents', (req, res) => {
  const now = new Date();
  const dateStr = `${now.getDate()} ${['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'][now.getMonth()]} ${now.getFullYear()}`;

  let contactPerson = '6285184709553';
  if (req.body.contactPerson !== undefined && String(req.body.contactPerson).trim() !== '') {
    if (!isValidWhatsAppE164(req.body.contactPerson)) {
      return res.status(400).json({
        status: 'error',
        message: 'Nomor WhatsApp harus 10–15 digit angka sesuai standar E.164'
      });
    }
    contactPerson = normalizeWhatsAppNumber(req.body.contactPerson);
  }
  
  const newDoc = {
    id: req.body.id || `DOC-UNTIDAR-${Date.now()}`,
    regNumber: req.body.regNumber || `${Math.floor(100 + Math.random() * 900)}/E/PM/HIMATIF/UNTIDAR/X/2026`,
    title: req.body.title || `Surat Permohonan Izin ${req.body.location || 'Fasilitas Kampus'}`,
    type: req.body.type || 'Peminjaman Fasilitas Kampus',
    eventName: req.body.eventName || 'Agenda Kegiatan Mahasiswa FT UNTIDAR',
    organization: req.body.organization || 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: req.body.destination || 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: req.body.location || 'Gedung FT 03 Ruang Kelas',
    borrowedItems: req.body.borrowedItems || req.body.location || 'Gedung FT 03 Ruang Kelas',
    eventDate: req.body.eventDate || 'Menyesuaikan Jadwal',
    eventTime: req.body.eventTime || '08.00 - 16.00 WIB',
    submitterName: req.body.submitterName || 'Emannuel Henji Pratama Putra',
    submitterNim: req.body.submitterNim || '2505060012',
    secretaryName: req.body.secretaryName || 'Hanif Abdillah Alatas',
    secretaryNim: req.body.secretaryNim || '2420506041',
    contactPerson,
    attachmentName: req.body.attachmentName || 'surat_permohonan_digitalwave_2026.pdf',
    status: 'menunggu_pelaksana',
    createdAt: dateStr,
    qrToken: req.body.qrToken || '',
    hashSha256: req.body.hashSha256 || '',
    dispositionNote: '',
    revisionNotes: '',
    secretaryApproval: req.body.secretaryApproval || { by: 'Hanif Abdillah Alatas', npm: '2420506041', at: dateStr },
    pelaksanaApproval: null,
    ketuaApproval: null,
    pembinaApproval: null
  };
  documents.unshift(newDoc);
  saveDocuments();
  res.status(201).json({ status: 'success', message: 'Draf surat berhasil diajukan', data: newDoc });
});

// Update / In-place Edit document details (Sekretaris Panitia / Pengunggah)
app.put('/api/v1/documents/:id', (req, res) => {
  const doc = documents.find(d => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  // Update allowed fields
  if (req.body.title) doc.title = req.body.title;
  if (req.body.location) doc.location = req.body.location;
  if (req.body.eventName) doc.eventName = req.body.eventName;
  if (req.body.eventDate) doc.eventDate = req.body.eventDate;
  if (req.body.eventTime) doc.eventTime = req.body.eventTime;
  if (req.body.contactPerson !== undefined && String(req.body.contactPerson).trim() !== '') {
    if (!isValidWhatsAppE164(req.body.contactPerson)) {
      return res.status(400).json({
        status: 'error',
        message: 'Nomor WhatsApp harus 10–15 digit angka sesuai standar E.164'
      });
    }
    doc.contactPerson = normalizeWhatsAppNumber(req.body.contactPerson);
  }
  if (req.body.type) doc.type = req.body.type;

  // If document was in revision, resubmit to next approval step
  if (doc.status === 'revisi') {
    doc.status = 'menunggu_pelaksana';
    doc.revisionNotes = '';
    doc.pelaksanaApproval = null;
    doc.ketuaApproval = null;
    doc.pembinaApproval = null;
    doc.dispositionNote = '';
  }

  saveDocuments();
  res.json({ status: 'success', message: 'Dokumen berhasil diperbarui', data: doc });
});

// Approve document (State Machine 4 Tahap)
app.post('/api/v1/documents/:id/approve', (req, res) => {
  const doc = documents.find(d => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const { role, dispositionNote } = req.body;
  const now = new Date();
  const dateStr = `${now.getDate()} ${['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'][now.getMonth()]} ${now.getFullYear()}`;

  if (role === 'sekretaris') {
    doc.secretaryApproval = { by: 'Hanif Abdillah Alatas', npm: '2420506041', at: dateStr };
    doc.status = 'menunggu_pelaksana';
  } else if (role === 'ketua_pelaksana') {
    doc.pelaksanaApproval = { by: 'Emannuel Henji Pratama Putra', npm: '2505060012', at: dateStr };
    doc.status = 'menunggu_ketua';
  } else if (role === 'ketua_himatif') {
    doc.ketuaApproval = { by: 'Naufal Miftakhul Siddiq', npm: '2440506060', at: dateStr };
    doc.status = 'menunggu_pembina';
  } else if (role === 'wadek') {
    doc.pembinaApproval = { by: 'Dr. Sigit Iswahyudi, S.T., M.T.', nip: '197510302021211005', at: dateStr };
    doc.dispositionNote = dispositionNote || 'ACC: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.';
    
    // Auto-generate Cryptographic Stamping: genuine UUID v4 and SHA-256 Digest
    const qrToken = crypto.randomUUID ? crypto.randomUUID() : `qr-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;
    const hash = crypto.createHash('sha256')
      .update(`${doc.id}-${doc.regNumber}-${doc.pembinaApproval.nip}-${Date.now()}`)
      .digest('hex');
    
    doc.qrToken = qrToken;
    doc.hashSha256 = hash;
    doc.status = 'disetujui';

    // Synchronize to Verification Service
    notifyVerificationService({
      token: qrToken,
      regNumber: doc.regNumber,
      title: doc.title,
      location: doc.location,
      eventDate: doc.eventDate,
      eventTime: doc.eventTime,
      submitterName: `${doc.submitterName} (Ketua Pelaksana)`,
      contactPerson: doc.contactPerson,
      verifiedBy: 'Dr. Sigit Iswahyudi, S.T., M.T. (Wakil Dekan I FT UNTIDAR)',
      dispositionNote: doc.dispositionNote,
      sha256Digest: hash
    });
  } else {
    return res.status(400).json({ status: 'error', message: `Peran ${role} tidak valid untuk pengesahan` });
  }

  saveDocuments();
  res.json({ status: 'success', message: `Status surat berhasil diperbarui ke: ${doc.status}`, data: doc });
});

// Reject / Revise document
app.post('/api/v1/documents/:id/reject', (req, res) => {
  const doc = documents.find(d => d.id === req.params.id);
  if (!doc) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const { role, reason } = req.body;
  doc.status = 'revisi';
  doc.revisionNotes = reason || `Perlu perbaikan draf berdasarkan evaluasi ${role}.`;

  saveDocuments();
  res.json({ status: 'success', message: 'Surat telah dikembalikan untuk revisi', data: doc });
});

// Delete document
app.delete('/api/v1/documents/:id', (req, res) => {
  const index = documents.findIndex(d => d.id === req.params.id);
  if (index === -1) return res.status(404).json({ status: 'error', message: 'Dokumen tidak ditemukan' });

  const deleted = documents.splice(index, 1)[0];
  saveDocuments();
  res.json({ status: 'success', message: 'Dokumen berhasil dihapus', data: { id: deleted.id } });
});

if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`[Document Service] Running on port ${PORT}`);
  });
}

module.exports = app;
