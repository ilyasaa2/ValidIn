import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:validin_mobile/core/api_client.dart';
import 'package:validin_mobile/core/api_exception.dart';
import 'package:validin_mobile/data/models.dart';
import 'package:validin_mobile/data/stores.dart';
import 'package:validin_mobile/data/validin_repository.dart';

/// Client HTTP yang dapat diputus-sambungkan untuk menyimulasikan Mode Pesawat / Offline
/// terhadap server API ValidIn yang benar-benar berjalan.
class SwitchableHttpClient extends http.BaseClient {
  SwitchableHttpClient(this._inner);

  final http.Client _inner;
  bool offline = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (offline) {
      return Future.error(
        http.ClientException(
          'Mode pesawat aktif (simulasi tanpa sinyal)',
          request.url,
        ),
      );
    }
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

void _check(bool condition, String scenarioLabel, String detail) {
  if (!condition) {
    stderr.writeln('✗ GAGAL — $scenarioLabel: $detail');
    exitCode = 1;
    throw StateError('Skenario gagal: $scenarioLabel');
  }
  stdout.writeln('✓ $scenarioLabel → $detail');
}

Future<void> main(List<String> args) async {
  final baseUrl = args.isNotEmpty
      ? args.first
      : (Platform.environment['API_URL'] ?? 'http://127.0.0.1:8000/api/v1');

  stdout.writeln('================================================================');
  stdout.writeln('UJI INTEGRASI CLIENT FLUTTER ↔ API VALIDIN v0.4.0');
  stdout.writeln('Target Endpoint : $baseUrl');
  stdout.writeln('================================================================');

  final rawHttp = http.Client();
  final netSwitch = SwitchableHttpClient(rawHttp);
  final tokenStore = InMemoryTokenStore();
  final kvStore = InMemoryKeyValueStore();

  var unauthorizedTriggered = false;
  final api = ApiClient(
    baseUrl: baseUrl,
    httpClient: netSwitch,
    onUnauthorized: () {
      unauthorizedTriggered = true;
      tokenStore.clearToken();
    },
  );
  final repo = ValidInRepository(
    api: api,
    store: kvStore,
    tokens: tokenStore,
  );

  final uniqueRunTag = DateTime.now().millisecondsSinceEpoch % 100000;
  final testRoom = 'Gedung FT 03 Ruang Uji E.03.$uniqueRunTag';
  const testDate = 'Sabtu, 28 November 2026';

  try {
    // Skenario 1: Login salah -> 401 UnauthorizedException
    try {
      await repo.login('2420506041', 'pin-salah-999');
      _check(false, '1. Login kredensial salah', 'Seharusnya melempar 401');
    } on UnauthorizedException catch (e) {
      _check(
        e.message.isNotEmpty,
        '1. Login kredensial salah (401)',
        'UnauthorizedException("${e.message}")',
      );
    }

    // Skenario 2: Login Sekretaris berhasil & token tersimpan + restoreSession
    final sekretaris = await repo.login('2420506041', '123456');
    final savedTok = await tokenStore.readToken();
    final restored = await repo.restoreSession();
    _check(
      savedTok != null && savedTok.isNotEmpty && restored?.idNum == '2420506041',
      '2. Login Sekretaris & pulihkan sesi',
      'user=${sekretaris.name}, token tersimpan (${savedTok!.length} kar)',
    );

    // Skenario 3: GET /documents online -> simpan ke cache lokal
    final docsOnline = await repo.documents();
    _check(
      !docsOnline.fromCache && docsOnline.data.isNotEmpty,
      '3. GET /documents (online)',
      '${docsOnline.data.length} surat diambil (fromCache: ${docsOnline.fromCache})',
    );

    // Skenario 4: GET /security-logs online -> simpan ke cache lokal
    final logsOnline = await repo.securityLogs();
    _check(
      !logsOnline.fromCache && logsOnline.data.isNotEmpty,
      '4. GET /security-logs (online)',
      '${logsOnline.data.length} log satpam diambil (fromCache: ${logsOnline.fromCache})',
    );

    // Skenario 5: POST /documents valid (online) -> 201 SubmitOutcome.created
    final dOnline = SubmissionDraft(
      regNumber: '201.$uniqueRunTag/E/PM/HIMATIF/UNTIDAR/2026',
      title: 'Permohonan Ruang Praktikum Jaringan $uniqueRunTag',
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Praktikum Administrasi Jaringan',
      location: testRoom,
      borrowedItems: 'Ruang kelas dan proyektor',
      eventDate: testDate,
      eventTime: '08.00 - 10.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: 'Hanif Abdillah Alatas',
      secretaryNim: '2420506041',
      contactPerson: '6285184709553',
    );
    final resCreated = await repo.submitDocument(dOnline);
    _check(
      resCreated.outcome == SubmitOutcome.created,
      '5. POST /documents valid (08.00-10.00)',
      '${resCreated.outcome} (id=${resCreated.document.id})',
    );

    // Skenario 6: Cek ketersediaan slot (/documents/availability)
    final slots = await repo.checkAvailability(
      location: testRoom,
      eventDate: testDate,
    );
    _check(
      slots.any((s) => s.eventTime.contains('08.00')),
      '6. GET /documents/availability',
      'Terdeteksi ${slots.length} slot terpakai (${slots.first.eventTime})',
    );

    // Skenario 7: Validasi gagal 422 (jam selesai < mulai & nomor WA tidak valid)
    final dInvalid = SubmissionDraft(
      regNumber: '202.$uniqueRunTag/E/PM/HIMATIF/UNTIDAR/2026',
      title: 'Uji Validasi',
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Kegiatan Uji',
      location: testRoom,
      borrowedItems: 'Proyektor',
      eventDate: testDate,
      eventTime: '15.00 - 13.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: 'Hanif Abdillah Alatas',
      secretaryNim: '2420506041',
      contactPerson: '08123',
    );
    try {
      await repo.submitDocument(dInvalid);
      _check(false, '7. Validasi 422', 'Seharusnya ditolak 422');
    } on ValidationException catch (e) {
      _check(
        e.errors.containsKey('eventTime') &&
            e.errors.containsKey('contactPerson'),
        '7. POST /documents tidak valid (422)',
        'ValidationException fields=${e.errors.keys.toList()}',
      );
    }

    // Skenario 8: Konflik jadwal ruangan langsung saat online -> 409 ConflictException
    final dOverlap = SubmissionDraft(
      regNumber: '203.$uniqueRunTag/E/PM/HIMATIF/UNTIDAR/2026',
      title: 'Permohonan Ruang Jam Irisan $uniqueRunTag',
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Rapat Koordinasi Divisi',
      location: testRoom,
      borrowedItems: 'Ruang kelas',
      eventDate: testDate,
      eventTime: '09.00 - 11.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: 'Hanif Abdillah Alatas',
      secretaryNim: '2420506041',
      contactPerson: '6285184709553',
    );
    try {
      await repo.submitDocument(dOverlap);
      _check(false, '8. Konflik jadwal 409', 'Seharusnya ditolak 409');
    } on ConflictException catch (e) {
      _check(
        e.errors.containsKey('eventTime'),
        '8. POST /documents jadwal irisan (409)',
        'ConflictException("${e.message}")',
      );
    }

    // Skenario 9: RBAC 403 — Akun Satpam mencoba mengajukan surat baru
    final satpamRepo = ValidInRepository(
      api: ApiClient(baseUrl: baseUrl, httpClient: http.Client()),
      store: InMemoryKeyValueStore(),
      tokens: InMemoryTokenStore(),
    );
    await satpamRepo.login('SAT-UNTIDAR-09', '000009');
    try {
      await satpamRepo.submitDocument(
        SubmissionDraft(
          regNumber: '204.$uniqueRunTag/E/PM/HIMATIF/UNTIDAR/2026',
          title: 'Percobaan Pengajuan oleh Satpam',
          type: 'Permohonan Izin Kegiatan',
          eventName: 'Apel Keamanan',
          location: 'Halaman FT',
          borrowedItems: 'Area parkir',
          eventDate: testDate,
          eventTime: '07.00 - 08.00 WIB',
          submitterName: 'Sutrisno',
          secretaryName: 'Sutrisno',
          contactPerson: '6285184709553',
        ),
      );
      _check(false, '9. RBAC 403 Satpam', 'Seharusnya ditolak 403');
    } on ForbiddenException catch (e) {
      final satpamQueue = await satpamRepo.pending();
      _check(
        satpamQueue.isEmpty,
        '9. RBAC Satpam ajukan surat (403)',
        'ForbiddenException("${e.message}"), antrean=${satpamQueue.length}',
      );
    }

    // Skenario 10: [Offline] Baca daftar surat & log dari cache lokal
    netSwitch.offline = true;
    final docsCached = await repo.documents();
    final logsCached = await repo.securityLogs();
    _check(
      docsCached.fromCache &&
          docsCached.savedAt != null &&
          logsCached.fromCache,
      '10. [Offline] GET /documents & /security-logs',
      '${docsCached.data.length} surat & ${logsCached.data.length} log dari cache (fromCache: true)',
    );

    // Skenario 11: [Offline] Ajukan 2 surat (slot 13-15 & 15-17) + coba sinkron saat offline
    final dOffline1 = SubmissionDraft(
      regNumber: '205.$uniqueRunTag/E/PM/HIMATIF/UNTIDAR/2026',
      title: 'Peminjaman Ruang Sesi Siang $uniqueRunTag',
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Pelatihan Git & CI/CD',
      location: testRoom,
      borrowedItems: 'Ruang kelas',
      eventDate: testDate,
      eventTime: '13.00 - 15.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: 'Hanif Abdillah Alatas',
      secretaryNim: '2420506041',
      contactPerson: '6285184709553',
    );
    final dOffline2 = SubmissionDraft(
      regNumber: '206.$uniqueRunTag/E/PM/HIMATIF/UNTIDAR/2026',
      title: 'Peminjaman Ruang Sesi Sore $uniqueRunTag',
      type: 'Peminjaman Tempat / Gedung',
      eventName: 'Uji OSPF & Routing',
      location: testRoom,
      borrowedItems: 'Ruang kelas',
      eventDate: testDate,
      eventTime: '15.00 - 17.00 WIB',
      submitterName: 'Emannuel Henji Pratama Putra',
      submitterNim: '2505060012',
      secretaryName: 'Hanif Abdillah Alatas',
      secretaryNim: '2420506041',
      contactPerson: '6285184709553',
    );
    final q1 = await repo.submitDocument(dOffline1);
    final q2 = await repo.submitDocument(dOffline2);
    final repOffline = await repo.syncPending();
    _check(
      q1.outcome == SubmitOutcome.queued &&
          q2.outcome == SubmitOutcome.queued &&
          repOffline.offline &&
          repOffline.remaining == 2,
      '11. [Offline] Ajukan 2× & syncPending()',
      'queued ×2; terkirim=${repOffline.sent}, tersisa=${repOffline.remaining}, offline=${repOffline.offline}',
    );

    // Skenario 12: Pengurus lain (online) mengambil slot 15.00-17.00 lebih dulu, lalu klien kembali online & sinkron
    final otherRepo = ValidInRepository(
      api: ApiClient(baseUrl: baseUrl, httpClient: http.Client()),
      store: InMemoryKeyValueStore(),
      tokens: InMemoryTokenStore(),
    );
    await otherRepo.login('2505060012', '123456');
    final takenOnline = await otherRepo.submitDocument(
      SubmissionDraft(
        regNumber: '207.$uniqueRunTag/E/PM/HIMATIF/UNTIDAR/2026',
        title: 'Rapat Inti Panitia Sore $uniqueRunTag',
        type: 'Peminjaman Tempat / Gedung',
        eventName: 'Evaluasi Panitia Pelaksana',
        location: testRoom,
        borrowedItems: 'Ruang kelas',
        eventDate: testDate,
        eventTime: '15.00 - 17.00 WIB',
        submitterName: 'Emannuel Henji Pratama Putra',
        submitterNim: '2505060012',
        secretaryName: 'Hanif Abdillah Alatas',
        secretaryNim: '2420506041',
        contactPerson: '6285184709553',
      ),
    );

    netSwitch.offline = false;
    final repOnline = await repo.syncPending();
    final sisaAntrean = await repo.pending();
    _check(
      takenOnline.outcome == SubmitOutcome.created &&
          repOnline.sent == 1 &&
          repOnline.failed == 1 &&
          repOnline.remaining == 1 &&
          sisaAntrean.single.lastError != null,
      '12. [Online] Sinkronisasi dengan konflik slot 15.00-17.00',
      'terkirim=${repOnline.sent}, ditolak=${repOnline.failed}, tersisa=${repOnline.remaining} (alasan: ${sisaAntrean.single.lastError})',
    );

    // Skenario 13: Idempotensi client_ref — kirim ulang dOffline1 yang sudah tercatat -> 200 alreadyRecorded
    final docsBeforeRetry = (await repo.documents()).data.length;
    final retryRes = await repo.submitDocument(dOffline1);
    final docsAfterRetry = (await repo.documents()).data.length;
    _check(
      retryRes.outcome == SubmitOutcome.alreadyRecorded &&
          docsBeforeRetry == docsAfterRetry,
      '13. Idempotensi kirim ulang client_ref sama',
      '${retryRes.outcome} (jumlah dokumen tetap $docsAfterRetry, tanpa duplikat)',
    );

    // Skenario 14: Token dicabut di server (/auth/logout) -> request berikutnya 401 -> onUnauthorized menghapus token
    final activeTokenBeforeRevoke = api.token!;
    // Cabut token dari sesi lain di server sementara client masih memegang token tersebut
    final revokerApi = ApiClient(baseUrl: baseUrl, httpClient: http.Client())
      ..token = activeTokenBeforeRevoke;
    await revokerApi.post('/auth/logout', const {}, protected: true);

    unauthorizedTriggered = false;
    try {
      await repo.api.get('/auth/me', protected: true);
      _check(false, '14. Token dicabut di server', 'Seharusnya 401');
    } on UnauthorizedException catch (e) {
      final tokAfter = await tokenStore.readToken();
      _check(
        unauthorizedTriggered && tokAfter == null,
        '14. Token dicabut di server (401)',
        '${e.message} → onUnauthorized=true, token lokal=$tokAfter',
      );
    }

    // Skenario 15: Rate Limit 429 pada percobaan login gagal ke-6 dalam 1 menit
    final rateId = 'uji-ratelimit-$uniqueRunTag@students.untidar.ac.id';
    RateLimitException? rateCaught;
    for (var attempt = 1; attempt <= 6; attempt++) {
      try {
        await repo.login(rateId, 'salah-$attempt');
      } on UnauthorizedException {
        // percobaan 1..5 menghasilkan 401
      } on RateLimitException catch (e) {
        rateCaught = e;
        break;
      }
    }
    _check(
      rateCaught != null && (rateCaught.retryAfterSeconds ?? 0) > 0,
      '15. Proteksi brute-force login ke-6 (429)',
      'RateLimitException(retryAfter: ${rateCaught!.retryAfterSeconds} detik)',
    );

    stdout.writeln('================================================================');
    stdout.writeln('SELURUH 15 SKENARIO UJI INTEGRASI LULUS DENGAN SUKSES (15/15)');
    stdout.writeln('================================================================');
  } finally {
    netSwitch.close();
  }
}
