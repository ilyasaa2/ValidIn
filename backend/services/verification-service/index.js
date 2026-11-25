const express = require('express');
const app = express();
app.use(express.json());

const PORT = process.env.PORT || 8004;

// Cache map for ultra-fast lookup by security guards
const TOKEN_CACHE = new Map([
  [
    '7e4b2d19-8663-4871-9f93-c4083a48e89f',
    {
      isValid: true,
      token: '7e4b2d19-8663-4871-9f93-c4083a48e89f',
      regNumber: '026.a/E/PM/HIMATIF/UNTIDAR/IX/2026',
      title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
      location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
      eventDate: 'Minggu dan Sabtu, 27 September & 3 Oktober 2026',
      eventTime: '06.00 - 16.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra (Ketua Pelaksana)',
      contactPerson: '+62 851-8470-9553 (Ilyasa)',
      verifiedBy: 'Dr. Sigit Iswahyudi, S.T., M.T. (Wakil Dekan I FT UNTIDAR)',
      dispositionNote: 'ACC dt 23/9/26: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.',
      sha256Digest: '4d830fba98e104928bfa102934ec784910293847561928374650192837461524'
    }
  ]
]);

// Health check
app.get('/health', (req, res) => res.json({ status: 'healthy', service: 'verification-service', cacheSize: TOKEN_CACHE.size }));

// List all verified tokens (for audit & dashboard)
app.get('/api/v1/verification', (req, res) => {
  const list = Array.from(TOKEN_CACHE.values());
  res.json({ status: 'success', total: list.length, data: list });
});

// Dynamic Token Registration (from Document Service or Notary)
app.post('/api/v1/verification/register', (req, res) => {
  const {
    token,
    regNumber,
    title,
    location,
    eventDate,
    eventTime,
    submitterName,
    contactPerson,
    verifiedBy,
    dispositionNote,
    sha256Digest
  } = req.body;

  if (!token) {
    return res.status(400).json({ status: 'error', message: 'Token UUID wajib disertakan' });
  }

  const record = {
    isValid: true,
    token,
    regNumber: regNumber || '000/E/PM/HIMATIF/UNTIDAR/2026',
    title: title || 'Surat Permohonan Fasilitas Kampus',
    location: location || 'Gedung FT 03 UNTIDAR',
    eventDate: eventDate || 'Sesuai Jadwal',
    eventTime: eventTime || '08.00 - 16.00 WIB',
    submitterName: submitterName || 'Panitia Pelaksana',
    contactPerson: contactPerson || '-',
    verifiedBy: verifiedBy || 'Dr. Sigit Iswahyudi, S.T., M.T. (Wakil Dekan I FT UNTIDAR)',
    dispositionNote: dispositionNote || 'ACC: Satpam mohon bantuan buka gedung.',
    sha256Digest: sha256Digest || 'sha256-verified-digest',
    registeredAt: new Date().toISOString()
  };

  TOKEN_CACHE.set(token, record);
  res.status(201).json({ status: 'success', message: 'Token verifikasi berhasil didaftarkan', data: record });
});

// Public Verification Endpoint for Security Guards (<50ms)
app.get('/api/v1/verification/:token', (req, res) => {
  const start = Date.now();
  const token = req.params.token.trim();
  let data = TOKEN_CACHE.get(token);

  // Fallback search by registration number or sha256 if queried
  if (!data) {
    for (const item of TOKEN_CACHE.values()) {
      if (item.regNumber === token || item.sha256Digest === token) {
        data = item;
        break;
      }
    }
  }

  if (!data) {
    return res.status(404).json({
      status: 'invalid',
      message: 'Token QR tidak terdaftar atau surat belum disahkan oleh Wakil Dekan.',
      latencyMs: Date.now() - start
    });
  }

  res.json({
    status: 'verified',
    data: data,
    latencyMs: Date.now() - start
  });
});

if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`[Verification Service - Satpam Gateway] Running on port ${PORT}`);
  });
}

module.exports = app;
