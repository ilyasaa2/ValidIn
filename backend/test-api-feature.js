const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');

// Ensure isolated test store before requiring api/index.js
const tmpDir = fs.existsSync('/tmp') ? '/tmp' : os.tmpdir();
const storeFile = path.join(tmpDir, 'validin_vercel_store_v2.json');
if (fs.existsSync(storeFile)) {
  try { fs.unlinkSync(storeFile); } catch (_) {}
}

const app = require('../api/index');

let server;
let baseUrl;

async function apiRequest(routePath, { method = 'GET', token, body, headers = {} } = {}) {
  const reqHeaders = {
    Accept: 'application/json',
    'Content-Type': 'application/json',
    'X-Client-Type': 'mobile',
    ...headers
  };
  if (token) {
    reqHeaders.Authorization = `Bearer ${token}`;
  }
  const res = await fetch(`${baseUrl}${routePath}`, {
    method,
    headers: reqHeaders,
    body: body !== undefined ? JSON.stringify(body) : undefined
  });
  const text = await res.text();
  let json = {};
  try {
    json = text ? JSON.parse(text) : {};
  } catch (_) {}
  return { status: res.status, headers: res.headers, json, rawText: text };
}

async function loginAs(identifier, password) {
  const res = await apiRequest('/api/v1/auth/login', {
    method: 'POST',
    body: { identifier, password }
  });
  assert.equal(res.status, 200, `Login ${identifier} gagal: ${res.rawText}`);
  return res.json.data;
}

test.before(async () => {
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  baseUrl = `http://127.0.0.1:${addr.port}`;
});

test.after(async () => {
  await new Promise((resolve) => server.close(resolve));
  if (fs.existsSync(storeFile)) {
    try { fs.unlinkSync(storeFile); } catch (_) {}
  }
});

const runTag = Date.now().toString(36).slice(-4).toUpperCase();
const testRoom = `Gedung FT 03 Ruang FeatureTest ${runTag}`;
const testDate = 'Minggu, 29 November 2026';

test('1. Health check mengembalikan status healthy & versi 0.4.0', async () => {
  const res = await apiRequest('/api/v1/health');
  assert.equal(res.status, 200);
  assert.equal(res.json.status, 'healthy');
  assert.equal(res.json.version, '0.4.0');
});

test('2. Login dengan PIN salah ditolak 401 dengan pesan Bahasa Indonesia', async () => {
  const res = await apiRequest('/api/v1/auth/login', {
    method: 'POST',
    body: { identifier: '2420506041', password: 'pin-salah-feature' }
  });
  assert.equal(res.status, 401);
  assert.equal(res.json.status, 'error');
  assert.match(res.json.message, /tidak cocok/i);
});

test('3. Login valid mengembalikan Bearer token & /auth/me tidak membocorkan passwordHash', async () => {
  const session = await loginAs('2420506041', '123456');
  assert.ok(session.token);
  assert.equal(session.user.passwordHash, undefined);
  assert.equal(session.user.salt, undefined);

  const me = await apiRequest('/api/v1/auth/me', { token: session.token });
  assert.equal(me.status, 200);
  assert.equal(me.json.data.idNum, '2420506041');
  assert.equal(me.json.data.passwordHash, undefined);
});

test('4. Logout mencabut token sehingga panggilan berikutnya ditolak 401', async () => {
  const session = await loginAs('2420506041', '123456');
  const out = await apiRequest('/api/v1/auth/logout', {
    method: 'POST',
    token: session.token,
    body: {}
  });
  assert.equal(out.status, 200);

  const afterLogout = await apiRequest('/api/v1/auth/me', { token: session.token });
  assert.equal(afterLogout.status, 401);
  assert.match(afterLogout.json.message, /dicabut|tidak valid/i);
});

test('5. Pengajuan surat valid mengembalikan 201 Created dengan status menunggu_pelaksana', async () => {
  const { token } = await loginAs('2420506041', '123456');
  const res = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token,
    body: {
      client_ref: crypto.randomUUID(),
      title: `Permohonan Ruang Praktikum ${runTag}`,
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Praktikum Sistem Terdistribusi',
      location: testRoom,
      borrowedItems: 'Ruang kelas dan proyektor',
      eventDate: testDate,
      eventTime: '08.00 - 10.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      contactPerson: '085184709553'
    }
  });
  assert.equal(res.status, 201);
  assert.equal(res.json.data.status, 'menunggu_pelaksana');
  assert.equal(res.json.data.contactPerson, '6285184709553');
});

test('6. Validasi input gagal (jam selesai < mulai & WA tidak valid) mengembalikan 422 + errors per field', async () => {
  const { token } = await loginAs('2420506041', '123456');
  const res = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token,
    body: {
      client_ref: crypto.randomUUID(),
      title: 'Uji',
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Uji Validasi',
      location: testRoom,
      eventDate: testDate,
      eventTime: '14.00 - 12.00 WIB',
      submitterName: 'Henji',
      contactPerson: '0812'
    }
  });
  assert.equal(res.status, 422);
  assert.ok(res.json.errors.title);
  assert.ok(res.json.errors.eventTime);
  assert.ok(res.json.errors.contactPerson);
});

test('7. Bentrok jadwal ruangan beririsan (09.00-11.00 vs 08.00-10.00) ditolak 409 Conflict', async () => {
  const { token } = await loginAs('2420506041', '123456');
  const res = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token,
    body: {
      client_ref: crypto.randomUUID(),
      title: `Permohonan Ruang Irisan ${runTag}`,
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Rapat Koordinasi',
      location: testRoom,
      eventDate: testDate,
      eventTime: '09.00 - 11.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      contactPerson: '6285184709553'
    }
  });
  assert.equal(res.status, 409);
  assert.ok(res.json.errors.eventTime);
  assert.match(res.json.message, /bentrok/i);
});

test('8. Kasus batas (boundary): slot bersebelahan 10.00-12.00 setelah 08.00-10.00 diterima 201 Created', async () => {
  const { token } = await loginAs('2420506041', '123456');
  const res = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token,
    body: {
      client_ref: crypto.randomUUID(),
      title: `Permohonan Ruang Bersebelahan ${runTag}`,
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Sesi Lanjutan Praktikum',
      location: testRoom,
      eventDate: testDate,
      eventTime: '10.00 - 12.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      contactPerson: '6285184709553'
    }
  });
  assert.equal(res.status, 201);
  assert.equal(res.json.data.eventTime, '10.00 - 12.00 WIB');
});

test('9. Idempotensi client_ref: pengiriman ulang mengembalikan 200 tanpa duplikasi', async () => {
  const { token } = await loginAs('2420506041', '123456');
  const sharedRef = crypto.randomUUID();
  const payload = {
    client_ref: sharedRef,
    title: `Permohonan Idempoten ${runTag}`,
    type: 'Permohonan Izin Kegiatan',
    eventName: 'Seminar Keamanan API',
    location: 'Auditorium FT 01',
    eventDate: testDate,
    eventTime: '13.00 - 15.00 WIB',
    submitterName: 'Emannuel Henji Pratama Putra',
    contactPerson: '6285184709553'
  };

  const first = await apiRequest('/api/v1/documents', { method: 'POST', token, body: payload });
  assert.equal(first.status, 201);

  const second = await apiRequest('/api/v1/documents', { method: 'POST', token, body: payload });
  assert.equal(second.status, 200);
  assert.equal(second.json.alreadyRecorded, true);
  assert.equal(second.json.data.id, first.json.data.id);
});

test('10. Otorisasi RBAC: peran Satpam ditolak 403 saat mengajukan surat baru', async () => {
  const { token } = await loginAs('SAT-UNTIDAR-09', '000009');
  const res = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token,
    body: {
      client_ref: crypto.randomUUID(),
      title: 'Percobaan Satpam Ajukan Surat',
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Apel Pos Jaga',
      location: 'Pos Satpam FT',
      eventDate: testDate,
      eventTime: '07.00 - 08.00 WIB',
      submitterName: 'Sutrisno',
      contactPerson: '6285184709553'
    }
  });
  assert.equal(res.status, 403);
});

test('11. Otorisasi tingkat objek (OWASP API1): Sekretaris B ditolak 403 saat ubah/hapus surat milik Sekretaris A', async () => {
  const secA = await loginAs('2420506041', '123456');
  const created = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: secA.token,
    body: {
      client_ref: crypto.randomUUID(),
      title: `Surat Milik Sekretaris A ${runTag}`,
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Rapat Kerja HIMATIF',
      location: 'Ruang Rapat FT',
      eventDate: testDate,
      eventTime: '15.00 - 16.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      contactPerson: '6285184709553'
    }
  });
  assert.equal(created.status, 201);
  const docId = created.json.data.id;

  // Admin mendaftarkan mahasiswa Sekretaris B yang berbeda
  const admin = await loginAs('ADMIN01', '123456');
  const uniqueNpm = `2499${String(Date.now()).slice(-6)}`;
  const regB = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: 'Sekretaris Lain Uji',
      idNum: uniqueNpm,
      password: 'password123',
      role: 'sekretaris'
    }
  });
  assert.equal(regB.status, 201);
  const loginB = await loginAs(uniqueNpm, 'password123');
  const tokenB = loginB.token;

  const putByB = await apiRequest(`/api/v1/documents/${docId}`, {
    method: 'PUT',
    token: tokenB,
    body: { title: 'Percobaan Mengubah Surat Orang Lain' }
  });
  assert.equal(putByB.status, 403);
  assert.match(putByB.json.message, /milik panitia lain/i);

  const delByB = await apiRequest(`/api/v1/documents/${docId}`, {
    method: 'DELETE',
    token: tokenB
  });
  assert.equal(delByB.status, 403);
  assert.match(delByB.json.message, /milik panitia lain/i);

  // Ketua Pelaksana tidak diperbolehkan menghapus surat (hanya Sekretaris penyusun) -> 403
  const pelaksanaLogin = await loginAs('2505060012', '123456');
  const delByPelaksana = await apiRequest(`/api/v1/documents/${docId}`, {
    method: 'DELETE',
    token: pelaksanaLogin.token
  });
  assert.equal(delByPelaksana.status, 403);
  assert.match(delByPelaksana.json.message, /Hanya Sekretaris Panitia/i);

  // Pemilik asli (Sekretaris A) tetap berhak menghapus draf miliknya sendiri
  const delByA = await apiRequest(`/api/v1/documents/${docId}`, {
    method: 'DELETE',
    token: secA.token
  });
  assert.equal(delByA.status, 200);
});

test('12. Dokumen & rute API tidak dikenal mengembalikan 404 JSON seragam tanpa stack trace', async () => {
  const missingDoc = await apiRequest('/api/v1/documents/DOC-TIDAK-TERDAFTAR-999');
  assert.equal(missingDoc.status, 404);
  assert.equal(missingDoc.json.status, 'error');

  const unknownRoute = await apiRequest('/api/v1/rute-tidak-ada');
  assert.equal(unknownRoute.status, 404);
  assert.equal(unknownRoute.json.status, 'error');
  assert.equal(unknownRoute.rawText.includes('<!DOCTYPE html>'), false);
});

test('13. Alur pengesahan berjenjang (Pelaksana -> Ketua -> Wadek) menerbitkan QR valid untuk verifikasi publik', async () => {
  const sec = await loginAs('2420506041', '123456');
  const created = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: {
      client_ref: crypto.randomUUID(),
      title: `Surat Uji Alur Lengkap ${runTag}`,
      type: 'Peminjaman Fasilitas / Alat',
      eventName: 'DigitalWave 2026',
      location: 'Gedung FT 03',
      eventDate: testDate,
      eventTime: '08.00 - 15.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      contactPerson: '6285184709553',
      requiresKetua: true,
      requiresPembina: true
    }
  });
  assert.equal(created.status, 201);
  const docId = created.json.data.id;

  const pelaksana = await loginAs('2505060012', '123456');
  const s1 = await apiRequest(`/api/v1/documents/${docId}/approve`, {
    method: 'POST',
    token: pelaksana.token,
    body: {}
  });
  assert.equal(s1.status, 200);
  assert.equal(s1.json.data.status, 'menunggu_ketua');

  const ketua = await loginAs('2440506060', '244050');
  const s2 = await apiRequest(`/api/v1/documents/${docId}/approve`, {
    method: 'POST',
    token: ketua.token,
    body: {}
  });
  assert.equal(s2.status, 200);
  assert.equal(s2.json.data.status, 'menunggu_pembina');

  const wadek = await loginAs('197510302021211005', '197510');
  const s3 = await apiRequest(`/api/v1/documents/${docId}/approve`, {
    method: 'POST',
    token: wadek.token,
    body: { dispositionNote: 'ACC untuk kegiatan mahasiswa FT.' }
  });
  assert.equal(s3.status, 200);
  assert.equal(s3.json.data.status, 'disetujui');
  assert.ok(s3.json.data.qrToken);
  assert.ok(s3.json.data.hashSha256);

  const verify = await apiRequest(`/api/v1/verification/${s3.json.data.qrToken}`);
  assert.equal(verify.status, 200);
  assert.equal(verify.json.status, 'verified');
  assert.equal(verify.json.data.isValid, true);
});

test('14. Rate-limit login (429 Too Many Requests) aktif pada percobaan gagal ke-6 dengan Retry-After', async () => {
  const email = `bruteforce-${runTag}@students.untidar.ac.id`;
  let sixth = null;
  for (let i = 1; i <= 6; i++) {
    const res = await apiRequest('/api/v1/auth/login', {
      method: 'POST',
      body: { identifier: email, password: `salah-${i}` }
    });
    if (i <= 5) {
      assert.equal(res.status, 401);
    } else {
      sixth = res;
    }
  }
  assert.equal(sixth.status, 429);
  assert.ok(Number(sixth.headers.get('retry-after')) > 0);
});

test('15. Header keamanan & validasi endpoint notary/sign mengembalikan 422 jika payload tidak lengkap', async () => {
  const health = await apiRequest('/api/v1/health');
  assert.equal(health.headers.get('x-content-type-options'), 'nosniff');
  assert.equal(health.headers.get('x-frame-options'), 'SAMEORIGIN');

  const { token } = await loginAs('hanif.abdillah@students.untidar.ac.id', '123456');

  const badSign = await apiRequest('/api/v1/notary/sign', {
    method: 'POST',
    token,
    body: { documentId: 'doc-1' }
  });
  assert.equal(badSign.status, 422);

  const okSign = await apiRequest('/api/v1/notary/sign', {
    method: 'POST',
    token,
    body: { documentId: 'doc-1', signerRole: 'wadek' }
  });
  assert.equal(okSign.status, 200);
  assert.ok(okSign.json.data.hashSha256);
});

test('16. Validasi anomali PDF menolak header palsu, PDF terpotong, terenkripsi, dan skrip berbahaya', async () => {
  const { token } = await loginAs('2420506041', '123456');

  const submitPdf = (attachmentName, rawContent) =>
    apiRequest('/api/v1/documents', {
      method: 'POST',
      token,
      body: {
        client_ref: crypto.randomUUID(),
        title: 'Uji Anomali PDF Surat Resmi',
        type: 'Permohonan Izin Kegiatan',
        eventName: 'Uji Validasi PDF',
        location: 'Ruang E.03.3.01',
        eventDate: `30 Desember 2026 ${runTag}`,
        eventTime: '09.00 - 10.00 WIB',
        submitterName: 'Emannuel Henji Pratama Putra',
        contactPerson: '6285184709553',
        attachmentName,
        attachmentBase64: Buffer.from(rawContent, 'latin1').toString('base64')
      }
    });

  // 1. Header palsu (bukan %PDF-)
  const fakeHeader = await submitPdf('palsu.pdf', '<html><body>Bukan PDF</body></html>                                                  ');
  assert.equal(fakeHeader.status, 422);
  assert.match(fakeHeader.json.message, /%PDF-/i);

  // 2. Terpotong tanpa %%EOF
  const truncated = await submitPdf('terpotong.pdf', '%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n                                     ');
  assert.equal(truncated.status, 422);
  assert.match(truncated.json.message, /%%EOF/i);

  // 3. Terkunci kata sandi (/Encrypt)
  const encrypted = await submitPdf(
    'terkunci.pdf',
    '%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\ntrailer\n<< /Root 1 0 R /Encrypt 5 0 R >>\n%%EOF'
  );
  assert.equal(encrypted.status, 422);
  assert.match(encrypted.json.message, /terenkripsi|sandi/i);

  // 4. Mengandung JavaScript berbahaya
  const maliciousJs = await submitPdf(
    'bahaya.pdf',
    '%PDF-1.4\n1 0 obj\n<< /Type /Action /S /JavaScript /JS (app.alert(1)) >>\nendobj\n%%EOF'
  );
  assert.equal(maliciousJs.status, 422);
  assert.match(maliciousJs.json.message, /JavaScript|skrip/i);

  // 5. Hasil scan CamScanner ditolak
  const camScanner = await submitPdf(
    'jurnal_scan.pdf',
    '%PDF-1.4\n1 0 obj\n<< /Producer (CamScanner) /Type /Catalog >>\nendobj\n%%EOF'
  );
  assert.equal(camScanner.status, 422);
  assert.match(camScanner.json.message, /CamScanner|scan/i);

  // 6. Dokumen lebih dari 3 halaman (dengan lampiran) tetap diterima
  const multiPagePdf = await submitPdf(
    'surat_7_halaman.pdf',
    '%PDF-1.4\n1 0 obj\n<< /Type /Pages /Count 7 /Kids [2 0 R] >>\nendobj\ntrailer\n<< /Root 1 0 R >>\n%%EOF'
  );
  assert.equal(multiPagePdf.status, 201);

  // 7. PDF valid (<= 3 halaman) lolos
  const validPdf = await submitPdf(
    'surat_sah.pdf',
    '%PDF-1.4\n1 0 obj\n<< /Type /Pages /Count 1 /Kids [2 0 R] >>\nendobj\ntrailer\n<< /Root 1 0 R >>\n%%EOF'
  );
  assert.equal(validPdf.status, 201);
});

test('17. Register publik & non-admin ditolak (401/403), serta akun belum terdaftar gagal login 401', async () => {
  const unregisteredLogin = await apiRequest('/api/v1/auth/login', {
    method: 'POST',
    body: { identifier: '2499999999', password: 'password123' }
  });
  assert.equal(unregisteredLogin.status, 401);
  assert.match(unregisteredLogin.json.message, /belum terdaftar|Admin/i);

  const anonRegister = await apiRequest('/api/v1/auth/register', {
    method: 'POST',
    body: { name: 'Penyusup', npm: '2499999999', password: 'password123', role: 'sekretaris' }
  });
  assert.equal(anonRegister.status, 401);

  const sec = await loginAs('2420506041', '123456');
  const nonAdminRegister = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: sec.token,
    body: { name: 'Non Admin', idNum: '2499999998', password: 'password123', role: 'sekretaris' }
  });
  assert.equal(nonAdminRegister.status, 403);
});

test('18. Admin dapat melihat daftar akun, mendaftarkan akun baru, dan akun baru berhasil login', async () => {
  const admin = await loginAs('ADMIN01', '123456');
  assert.equal(admin.user.role, 'admin');

  const listRes = await apiRequest('/api/v1/admin/users', { token: admin.token });
  assert.equal(listRes.status, 200);
  assert.ok(Array.isArray(listRes.json.data));
  assert.ok(listRes.json.data.some((u) => u.idNum === 'ADMIN01'));

  const newNpm = `2588${String(Date.now()).slice(-6)}`;
  const createRes = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: 'Budi Santoso Baru',
      idNum: newNpm,
      role: 'ketua_pelaksana',
      password: 'pinbaru123'
    }
  });
  assert.equal(createRes.status, 201);
  assert.equal(createRes.json.data.user.idNum, newNpm);

  const loginNew = await loginAs(newNpm, 'pinbaru123');
  assert.equal(loginNew.user.name, 'Budi Santoso Baru');
  assert.equal(loginNew.user.role, 'ketua_pelaksana');

  const delRes = await apiRequest(`/api/v1/admin/users/${createRes.json.data.user.id}`, {
    method: 'DELETE',
    token: admin.token
  });
  assert.equal(delRes.status, 200);
});

test('19. Regresi keamanan: tolak akses tanpa token, cross-sign pelaksana, edit bentrok jadwal, & status regression', async () => {
  // 1. Tanpa token ditolak 401 untuk approve & delete
  const anonApprove = await apiRequest('/api/v1/documents/DOC-UNTIDAR-026B/approve', {
    method: 'POST',
    headers: { 'X-Client-Type': 'web' },
    body: { role: 'wadek' }
  });
  assert.equal(anonApprove.status, 401);

  const anonDelete = await apiRequest('/api/v1/documents/DOC-UNTIDAR-026A', {
    method: 'DELETE',
    headers: { 'X-Client-Type': 'web' }
  });
  assert.equal(anonDelete.status, 401);

  // 2. Validasi field berlaku sama untuk request Web (tanpa X-Client-Type mobile)
  const sec = await loginAs('2420506041', '123456');
  const badWebDoc = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    headers: { 'X-Client-Type': 'web' },
    body: { eventTime: '18.00 - 07.00 WIB' }
  });
  assert.equal(badWebDoc.status, 422);
  assert.ok(badWebDoc.json.errors.title);
  assert.ok(badWebDoc.json.errors.eventTime);

  // 3. Cross-sign Ketua Pelaksana lain ditolak 403
  const admin = await loginAs('ADMIN01', '123456');
  const pelBNpm = `2599${String(Date.now()).slice(-6)}`;
  const regPelB = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: { name: 'Ketua Pelaksana Lain', idNum: pelBNpm, password: 'password123', role: 'ketua_pelaksana' }
  });
  assert.equal(regPelB.status, 201);
  const pelB = await loginAs(pelBNpm, 'password123');

  const slotRoom = `Ruang Uji Keamanan ${runTag}`;
  const docTarget = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: {
      client_ref: crypto.randomUUID(),
      title: `Surat Khusus Henji ${runTag}`,
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Uji Cross Sign',
      location: slotRoom,
      eventDate: testDate,
      eventTime: '08.00 - 10.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      contactPerson: '6285184709553',
      requiresKetua: false,
      requiresPembina: false
    }
  });
  assert.equal(docTarget.status, 201);

  const wrongPelApprove = await apiRequest(`/api/v1/documents/${docTarget.json.data.id}/approve`, {
    method: 'POST',
    token: pelB.token,
    body: {}
  });
  assert.equal(wrongPelApprove.status, 403);

  // 4. PUT edit ke jadwal bentrok ditolak 409 Conflict
  const docSecond = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: {
      client_ref: crypto.randomUUID(),
      title: `Surat Edit Bentrok ${runTag}`,
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Uji Edit Bentrok',
      location: slotRoom,
      eventDate: testDate,
      eventTime: '11.00 - 13.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      contactPerson: '6285184709553'
    }
  });
  assert.equal(docSecond.status, 201);

  const editConflict = await apiRequest(`/api/v1/documents/${docSecond.json.data.id}`, {
    method: 'PUT',
    token: sec.token,
    body: { eventTime: '08.30 - 10.30 WIB' }
  });
  assert.equal(editConflict.status, 409);

  // 5. Surat yang sudah disetujui tidak bisa di-approve ulang / diturunkan statusnya
  const henji = await loginAs('2505060012', '123456');
  const okPelApprove = await apiRequest(`/api/v1/documents/${docTarget.json.data.id}/approve`, {
    method: 'POST',
    token: henji.token,
    body: {}
  });
  assert.equal(okPelApprove.status, 200);
  assert.equal(okPelApprove.json.data.status, 'disetujui');

  const revertApproved = await apiRequest(`/api/v1/documents/${docTarget.json.data.id}/approve`, {
    method: 'POST',
    token: sec.token,
    body: {}
  });
  assert.equal(revertApproved.status, 409);
});

test('20. Regresi QA: tolak regNumber duplikat 409, tolak edit setelah tanda tangan 403, & verifikasi kirim eventName + submitterNim', async () => {
  const sec = await loginAs('2420506041', '123456');
  const romanMonths = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'];
  const now = new Date();
  const romanNow = romanMonths[now.getMonth()];
  const suffixChar = String.fromCharCode(97 + (now.getMilliseconds() % 26));
  const seq3 = String((now.getSeconds() * 10 + (now.getMinutes() % 10)) % 899 + 100);
  const uniqueReg = `${seq3}.${suffixChar}/E/PH/HIMATIF/UNTIDAR/${romanNow}/${now.getFullYear()}`;
  const doc1 = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: {
      client_ref: crypto.randomUUID(),
      regNumber: uniqueReg,
      title: `Surat Unik RegNumber ${runTag}`,
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Seminar Keamanan QA',
      location: `Ruang QA ${runTag}`,
      eventDate: testDate,
      eventTime: '08.00 - 10.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      contactPerson: '6285184709553',
      requiresKetua: false,
      requiresPembina: true
    }
  });
  assert.equal(doc1.status, 201);

  // 1. Duplikat regNumber ditolak 409
  const dupRegDoc = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: {
      client_ref: crypto.randomUUID(),
      regNumber: uniqueReg,
      title: `Surat Duplikat RegNumber ${runTag}`,
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Seminar Duplikat',
      location: `Ruang QA 2 ${runTag}`,
      eventDate: testDate,
      eventTime: '11.00 - 13.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      contactPerson: '6285184709553'
    }
  });
  assert.equal(dupRegDoc.status, 409);

  // 2. Pelaksana approve -> menunggu_pembina, lalu Sekretaris tidak bisa edit (bait-and-switch blocked 403)
  const henji = await loginAs('2505060012', '123456');
  const pelApp = await apiRequest(`/api/v1/documents/${doc1.json.data.id}/approve`, {
    method: 'POST',
    token: henji.token,
    body: {}
  });
  assert.equal(pelApp.status, 200);
  assert.equal(pelApp.json.data.status, 'menunggu_pembina');

  const tamperEdit = await apiRequest(`/api/v1/documents/${doc1.json.data.id}`, {
    method: 'PUT',
    token: sec.token,
    body: { title: 'Judul Diubah Diam-Diam Setelah TTD' }
  });
  assert.equal(tamperEdit.status, 403);

  // 3. Wadek approve -> verification mengembalikan eventName, submitterNim, dan sha256Digest terikat
  const wadek = await loginAs('197510302021211005', '197510');
  const wadekApp = await apiRequest(`/api/v1/documents/${doc1.json.data.id}/approve`, {
    method: 'POST',
    token: wadek.token,
    body: { dispositionNote: 'ACC QA' }
  });
  assert.equal(wadekApp.status, 200);

  const ver = await apiRequest(`/api/v1/verification/${wadekApp.json.data.qrToken}`);
  assert.equal(ver.status, 200);
  assert.equal(ver.json.data.eventName, 'Seminar Keamanan QA');
  assert.equal(ver.json.data.submitterNim, '2505060012');
  assert.equal(ver.json.data.sha256Digest.length, 64);
});

test('21. Validasi Ketat: tolak tanggal fiktif (30 Feb), jam >23.59 (26.00-28.00), Romawi salah, nomor acak, & teks asal-asalan (422)', async () => {
  const sec = await loginAs('2420506041', '123456');
  const romanMonths = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'];
  const now = new Date();
  const romanNow = romanMonths[now.getMonth()];
  const wrongRoman = romanNow === 'IX' ? 'XII' : 'IX';
  const yearNow = now.getFullYear();

  const makePayload = (overrides = {}) => ({
    client_ref: crypto.randomUUID(),
    regNumber: `912/E/PH/HIMATIF/UNTIDAR/${romanNow}/${yearNow}`,
    title: 'Surat Permohonan Izin Workshop Cloud Computing 2027',
    type: 'Permohonan Izin Kegiatan',
    eventName: 'Workshop Cloud Computing HIMATIF',
    destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: 'Auditorium Gedung FT 01 Lantai 3',
    borrowedItems: 'Auditorium FT 01 dan sistem audio resmi kampus',
    eventDate: testDate,
    eventTime: '08.00 - 15.00 WIB',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    contactPerson: '6285184709553',
    requiresKetua: true,
    requiresPembina: true,
    ...overrides
  });

  // 1. Tanggal fiktif 30 Februari 2027
  const feb30 = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({ eventDate: 'MINGGU, 30 FEBRUARI 2027' })
  });
  assert.equal(feb30.status, 422);

  // 2. Hari tidak cocok dengan kalender nyata (28 Feb 2027 = Minggu, bukan Senin)
  const wrongDay = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({ eventDate: 'Senin, 28 Februari 2027' })
  });
  assert.equal(wrongDay.status, 422);

  // 3. Jam mustahil 26.00-28.00
  const badTime = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({ eventTime: '26.00-28.00' })
  });
  assert.equal(badTime.status, 422);

  // 4. Nomor surat acak & bulan Romawi tidak sinkron dengan tanggal pembuatan surat
  const badSerial = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({ regNumber: `03090932/G/KS/HIMATIF/UNTIDAR/${romanNow}/${yearNow}` })
  });
  assert.equal(badSerial.status, 422);

  const badRoman = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({
      regNumber: `913/E/PH/HIMATIF/UNTIDAR/${wrongRoman}/${yearNow}`,
      letterDate: `10 ${['Januari','Februari','Maret','April','Mei','Juni','Juli','Agustus','September','Oktober','November','Desember'][now.getMonth()]} ${yearNow}`
    })
  });
  assert.equal(badRoman.status, 422);

  // 5. Isian teks tidak formal ("SAYA", "MAKAN", "AYO BRO", "WARJO", "MM")
  const nonsense = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({
      destination: 'SAYA',
      title: 'MAKAN',
      eventName: 'AYO BRO',
      location: 'WARJO',
      borrowedItems: 'MM'
    })
  });
  assert.equal(nonsense.status, 422);
});

test('22. Role-to-Person Binding, Gelar Akademik, & Struktur Digit NIP/NPM (422)', async () => {
  const sec = await loginAs('2420506041', '123456');
  const romanMonths = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'];
  const now = new Date();
  const romanNow = romanMonths[now.getMonth()];
  const yearNow = now.getFullYear();

  const makePayload = (overrides = {}) => ({
    client_ref: crypto.randomUUID(),
    regNumber: `914/E/PH/HIMATIF/UNTIDAR/${romanNow}/${yearNow}`,
    title: 'Surat Permohonan Izin Seminar Role Binding 2027',
    type: 'Permohonan Izin Kegiatan',
    eventName: 'Seminar Keamanan Jabatan UNTIDAR',
    destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: 'Auditorium Gedung FT 01 Lantai 3',
    borrowedItems: 'Auditorium Gedung FT 01 dan fasilitas sound resmi',
    eventDate: testDate,
    eventTime: '08.00 - 12.00 WIB',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    contactPerson: '6285184709553',
    requiresKetua: true,
    requiresPembina: true,
    ...overrides
  });

  // 1. Tertukar jabatan: Ketua HIMATIF ditaruh di kolom Ketua Pelaksana
  const swappedRole = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({
      submitterName: 'Naufal Miftakhul Siddiq',
      submitterNim: '2440506060'
    })
  });
  assert.equal(swappedRole.status, 422);
  assert.match(swappedRole.json.errors.submitterName[0], /Ketidaksesuaian Jabatan.*Ketua HIMATIF.*bukan Ketua Pelaksana/);

  // 2. Hilang gelar akademik pada pejabat dosen/Wadek FT
  const missingAcademicTitle = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({
      pembinaName: 'Sigit Iswahyudi',
      pembinaNip: '197510302021211005'
    })
  });
  assert.equal(missingAcademicTitle.status, 422);
  assert.match(missingAcademicTitle.json.errors.pembinaName[0], /Gelar Akademik/);

  // 3. Panjang digit NIP != 18 dan NPM mengandung huruf ditolak 422
  const badNipLen = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({
      pembinaName: 'Dr. Sigit Iswahyudi, S.T., M.T.',
      pembinaNip: '197510302021'
    })
  });
  assert.equal(badNipLen.status, 422);
  assert.match(badNipLen.json.errors.pembinaName[0], /18 digit/);

  const badNpmChar = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: sec.token,
    body: makePayload({
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '250506001A'
    })
  });
  assert.equal(badNpmChar.status, 422);
  assert.match(badNpmChar.json.errors.submitterName[0], /tidak boleh mengandung huruf/);
});

test('23. Otorisasi Hapus Pembuat Surat (termasuk sudah disahkan) & Edit-Reset Sekretaris: Hanif vs Rayfal', async () => {
  const admin = await loginAs('ADMIN01', '123456');
  const rayfalNpm = `2477${String(Date.now()).slice(-6)}`;
  const regRayfal = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: 'Rayfal Sekretaris Panitia',
      idNum: rayfalNpm,
      password: 'password123',
      role: 'sekretaris'
    }
  });
  assert.equal(regRayfal.status, 201);

  const hanif = await loginAs('2420506041', '123456');
  const rayfal = await loginAs(rayfalNpm, 'password123');
  const pelaksana = await loginAs('2505060012', '123456');
  const wadek = await loginAs('197510302021211005', '197510');
  const romanMonths = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'];
  const now = new Date();
  const romanNow = romanMonths[now.getMonth()];
  const yearNow = now.getFullYear();

  // 1. Rayfal membuat surat atas nama Rayfal
  const rayfalDoc = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: rayfal.token,
    body: {
      client_ref: crypto.randomUUID(),
      regNumber: `915/E/PH/HIMATIF/UNTIDAR/${romanNow}/${yearNow}`,
      title: 'Surat Permohonan Izin Seminar Rayfal 2027',
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Seminar Mahasiswa FT Rayfal',
      destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
      location: 'Auditorium Gedung FT 01 Lantai 3',
      borrowedItems: 'Auditorium Gedung FT 01 dan fasilitas audio',
      eventDate: testDate,
      eventTime: '08.00 - 11.00 WIB',
      secretaryName: 'Rayfal Sekretaris Panitia',
      secretaryNim: rayfalNpm,
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      contactPerson: '6285184709553',
      checkConflict: false
    }
  });
  assert.equal(rayfalDoc.status, 201);

  // Hanif tidak bisa menghapus surat milik Rayfal -> 403
  const hanifDeletesRayfal = await apiRequest(`/api/v1/documents/${rayfalDoc.json.data.id}`, {
    method: 'DELETE',
    token: hanif.token
  });
  assert.equal(hanifDeletesRayfal.status, 403);
  assert.match(hanifDeletesRayfal.json.message, /Gagal Menghapus.*Rayfal/);

  // 2. Hanif membuat surat & disahkan penuh sampai disetujui (QR terbit)
  const hanifDoc = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: hanif.token,
    body: {
      client_ref: crypto.randomUUID(),
      regNumber: `916/E/PH/HIMATIF/UNTIDAR/${romanNow}/${yearNow}`,
      title: 'Surat Permohonan Izin Kegiatan Hanif 2027',
      type: 'Permohonan Izin Kegiatan',
      eventName: 'Workshop DigitalWave Hanif',
      destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
      location: 'Auditorium Gedung FT 01 Lantai 3',
      borrowedItems: 'Auditorium Gedung FT 01 dan sound system',
      eventDate: testDate,
      eventTime: '12.00 - 15.00 WIB',
      secretaryName: 'Hanif Abdillah Alatas',
      secretaryNim: '2420506041',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      contactPerson: '6285184709553',
      requiresKetua: false,
      requiresPembina: true,
      checkConflict: false
    }
  });
  assert.equal(hanifDoc.status, 201);

  const pelApp = await apiRequest(`/api/v1/documents/${hanifDoc.json.data.id}/approve`, {
    method: 'POST',
    token: pelaksana.token,
    body: {}
  });
  assert.equal(pelApp.status, 200);
  const wadekApp = await apiRequest(`/api/v1/documents/${hanifDoc.json.data.id}/approve`, {
    method: 'POST',
    token: wadek.token,
    body: { dispositionNote: 'ACC Uji Edit/Hapus' }
  });
  assert.equal(wadekApp.status, 200);
  assert.equal(wadekApp.json.data.status, 'disetujui');

  // Sekretaris pemilik BISA edit dengan resetWorkflow=true -> mereset ke menunggu_sekretaris
  const hanifEditReset = await apiRequest(`/api/v1/documents/${hanifDoc.json.data.id}`, {
    method: 'PUT',
    token: hanif.token,
    body: {
      title: 'Surat Permohonan Izin Kegiatan Hanif Revisi 2027',
      resetWorkflow: true
    }
  });
  assert.equal(hanifEditReset.status, 200);
  assert.equal(hanifEditReset.json.data.status, 'menunggu_sekretaris');
  assert.equal(hanifEditReset.json.data.pembinaApproval, null);

  // Rayfal tetap ditolak menghapus surat Hanif -> 403
  const rayfalDeletesHanif = await apiRequest(`/api/v1/documents/${hanifDoc.json.data.id}`, {
    method: 'DELETE',
    token: rayfal.token
  });
  assert.equal(rayfalDeletesHanif.status, 403);
  assert.match(rayfalDeletesHanif.json.message, /Gagal Menghapus.*Hanif Abdillah Alatas/);

  // Hanif sebagai pembuat BISA menghapus surat miliknya sendiri -> 200
  const hanifDeletesOwn = await apiRequest(`/api/v1/documents/${hanifDoc.json.data.id}`, {
    method: 'DELETE',
    token: hanif.token
  });
  assert.equal(hanifDeletesOwn.status, 200);

  // Rayfal bisa menghapus surat buatannya sendiri -> 200
  const rayfalDeletesOwn = await apiRequest(`/api/v1/documents/${rayfalDoc.json.data.id}`, {
    method: 'DELETE',
    token: rayfal.token
  });
  assert.equal(rayfalDeletesOwn.status, 200);
});

test('24. Admin registrasi akun: tolak emoji, karakter aneh/zero-width pada nama/password/email/ID, terima gelar akademik valid', async () => {
  const admin = await loginAs('ADMIN01', '123456');
  const uniqueSuffix = String(Date.now()).slice(-6);

  // 1. Nama mengandung emoji -> ditolak 422
  const emojiNameRes = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: 'Budi Santoso 🔥',
      idNum: `2611${uniqueSuffix}`,
      password: 'ValidPin123',
      role: 'sekretaris'
    }
  });
  assert.equal(emojiNameRes.status, 422);
  assert.ok(emojiNameRes.json.errors.name);

  // 2. Nama menggunakan angka / simbol aneh / huruf fancy unicode -> ditolak 422
  const weirdNameRes = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: '𝐇𝐚𝐧𝐢𝐟 @#$123',
      idNum: `2612${uniqueSuffix}`,
      password: 'ValidPin123',
      role: 'sekretaris'
    }
  });
  assert.equal(weirdNameRes.status, 422);
  assert.ok(weirdNameRes.json.errors.name);

  // 3. Password mengandung emoji / spasi / zero-width -> ditolak 422
  const emojiPassRes = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: 'Budi Santoso',
      idNum: `2613${uniqueSuffix}`,
      password: 'pass😎123',
      role: 'sekretaris'
    }
  });
  assert.equal(emojiPassRes.status, 422);
  assert.ok(emojiPassRes.json.errors.password);

  const spacePassRes = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: 'Budi Santoso',
      idNum: `2614${uniqueSuffix}`,
      password: 'pass 1234',
      role: 'sekretaris'
    }
  });
  assert.equal(spacePassRes.status, 422);
  assert.ok(spacePassRes.json.errors.password);

  // 4. ID non-student berisi emoji / karakter aneh -> ditolak 422
  const weirdIdRes = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: 'Petugas Keamanan Baru',
      idNum: `SAT🔥${uniqueSuffix}`,
      password: 'ValidPin123',
      role: 'satpam'
    }
  });
  assert.equal(weirdIdRes.status, 422);
  assert.ok(weirdIdRes.json.errors.idNum);

  // 5. Nama dengan gelar akademik valid & simbol password ASCII standar -> diterima 201, lalu bersih dihapus
  const validNip = `198501012010${uniqueSuffix}`;
  const validRes = await apiRequest('/api/v1/admin/users', {
    method: 'POST',
    token: admin.token,
    body: {
      name: 'Dr. Ahmad Izzuddin, S.T., M.T.',
      idNum: validNip,
      password: 'ValidIn@2026!',
      role: 'wadek',
      title: 'Wakil Dekan FT UNTIDAR'
    }
  });
  assert.equal(validRes.status, 201);
  assert.equal(validRes.json.data.user.name, 'Dr. Ahmad Izzuddin, S.T., M.T.');

  const cleanUp = await apiRequest(`/api/v1/admin/users/${validRes.json.data.user.id}`, {
    method: 'DELETE',
    token: admin.token
  });
  assert.equal(cleanUp.status, 200);
});

test('25. Input surat (create, edit, disposisi, revisi, pencabutan): tolak emoji & karakter tidak standar (422)', async () => {
  const hanif = await loginAs('2420506041', '123456');
  const pelaksana = await loginAs('2505060012', '123456');
  const wadek = await loginAs('197510302021211005', '197510');
  const futureDate = 'Sabtu, 16 Januari 2027';
  const validBase = {
    title: 'Surat Permohonan Peminjaman Gedung FT 03',
    type: 'Peminjaman Tempat / Gedung',
    eventName: 'Pelatihan Keamanan Siber Mahasiswa FT',
    destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    location: `Gedung FT 03 Ruang Uji Emoji ${runTag}`,
    borrowedItems: 'Ruang kelas dan fasilitas proyektor',
    eventDate: futureDate,
    eventTime: '08.00 - 11.00 WIB',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    contactPerson: '6285184709553',
    contactName: 'Ilyasa',
    requiresKetua: false,
    requiresPembina: true
  };

  // 1. Tujuan surat mengandung emoji "Yth. Rektor 🤭🤭🤭" -> ditolak 422
  const destEmojiRes = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: hanif.token,
    body: { ...validBase, destination: 'Yth. Rektor 🤭🤭🤭 di Universitas Tidar' }
  });
  assert.equal(destEmojiRes.status, 422);
  assert.ok(destEmojiRes.json.errors.destination);

  // 2. Perihal, lokasi, rincian, dan nama CP mengandung emoji -> ditolak 422
  const multiEmojiRes = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: hanif.token,
    body: {
      ...validBase,
      title: 'Surat Permohonan Izin Kegiatan 🔥',
      location: 'Auditorium FT 01 🏢',
      borrowedItems: 'Ruang aula utama ⭐',
      contactName: 'Ilyasa 😎'
    }
  });
  assert.equal(multiEmojiRes.status, 422);
  assert.ok(multiEmojiRes.json.errors.title);
  assert.ok(multiEmojiRes.json.errors.location);
  assert.ok(multiEmojiRes.json.errors.borrowedItems);
  assert.ok(multiEmojiRes.json.errors.contactName);

  // 3. Buat surat bersih -> berhasil 201
  const cleanDocRes = await apiRequest('/api/v1/documents', {
    method: 'POST',
    token: hanif.token,
    body: validBase
  });
  assert.equal(cleanDocRes.status, 201);
  const docId = cleanDocRes.json.data.id;

  // 4. Edit surat memasukkan emoji di destination -> ditolak 422
  const editEmojiRes = await apiRequest(`/api/v1/documents/${docId}`, {
    method: 'PUT',
    token: hanif.token,
    body: { destination: 'Yth. Rektor 🤭🤭🤭 di Universitas Tidar' }
  });
  assert.equal(editEmojiRes.status, 422);
  assert.ok(editEmojiRes.json.errors.destination);

  // 5. Pelaksana tanda tangan -> Wadek coba isi disposisi pakai emoji -> ditolak 422
  const pelApp = await apiRequest(`/api/v1/documents/${docId}/approve`, {
    method: 'POST',
    token: pelaksana.token,
    body: { role: 'ketua_pelaksana' }
  });
  assert.equal(pelApp.status, 200);

  const dispEmojiRes = await apiRequest(`/api/v1/documents/${docId}/approve`, {
    method: 'POST',
    token: wadek.token,
    body: { role: 'wadek', dispositionNote: 'ACC disetujui 👍' }
  });
  assert.equal(dispEmojiRes.status, 422);
  assert.ok(dispEmojiRes.json.errors.dispositionNote);

  // 6. Disposisi bersih -> sah 200, lalu coba revoke dengan emoji -> ditolak 422
  const wadekOk = await apiRequest(`/api/v1/documents/${docId}/approve`, {
    method: 'POST',
    token: wadek.token,
    body: { role: 'wadek', dispositionNote: 'ACC: Silakan digunakan sesuai jadwal resmi.' }
  });
  assert.equal(wadekOk.status, 200);

  const revokeEmoji = await apiRequest(`/api/v1/documents/${docId}/revoke`, {
    method: 'POST',
    token: wadek.token,
    body: { reason: 'Kegiatan dibatalkan ❌' }
  });
  assert.equal(revokeEmoji.status, 422);
  assert.ok(revokeEmoji.json.errors.reason);

  // Bersihkan surat uji
  const cleanupDoc = await apiRequest(`/api/v1/documents/${docId}`, {
    method: 'DELETE',
    token: hanif.token
  });
  assert.equal(cleanupDoc.status, 200);
});
