import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:validin_mobile/core/api_client.dart';
import 'package:validin_mobile/core/api_exception.dart';
import 'package:validin_mobile/data/models.dart';
import 'package:validin_mobile/data/stores.dart';
import 'package:validin_mobile/data/validin_repository.dart';
import 'package:validin_mobile/state/auth_controller.dart';
import 'package:validin_mobile/state/documents_controller.dart';
import 'package:validin_mobile/state/submission_controller.dart';
import 'package:validin_mobile/state/ui_state.dart';

SubmissionDraft _sampleDraft({
  String? clientRef,
  String title = 'Surat Permohonan Peminjaman Ruang Kelas FT 03',
  String eventTime = '08.00 - 10.00 WIB',
}) {
  return SubmissionDraft(
    clientRef: clientRef,
    regNumber: '101/E/PM/HIMATIF/UNTIDAR/2026',
    title: title,
    type: 'Peminjaman Tempat / Gedung',
    eventName: 'Workshop Jaringan HIMATIF',
    location: 'Gedung FT 03 Ruang E.03.3.04',
    borrowedItems: 'Ruang kelas E.03.3.04 dan proyektor',
    eventDate: 'Sabtu, 14 November 2026',
    eventTime: eventTime,
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    contactPerson: '6285184709553',
  );
}

void main() {
  group('Client v0.4 Architecture & State Tests (MockClient)', () {
    test('1. DocumentsController transitions Idle -> Loading -> Success',
        () async {
      final states = <Type>[];
      final mock = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': [
              {
                'id': 'DOC-1',
                'regNumber': '001/E/PM/HIMATIF/UNTIDAR/2026',
                'title': 'Peminjaman Gedung FT 03',
                'type': 'Peminjaman Tempat / Gedung',
                'eventName': 'DigitalWave',
                'location': 'Gedung FT 03',
                'eventDate': 'Sabtu, 14 November 2026',
                'eventTime': '08.00 - 12.00 WIB',
                'submitterName': 'Henji',
                'contactPerson': '6285184709553',
                'status': 'menunggu_pelaksana',
                'qrToken': 'uuid-1',
                'dispositionNote': '',
              }
            ],
          }),
          200,
        );
      });

      final repo = ValidInRepository(
        api: ApiClient(httpClient: mock),
        store: InMemoryKeyValueStore(),
        tokens: InMemoryTokenStore(),
      );
      final ctrl = DocumentsController(repo);
      expect(ctrl.state, isA<Idle<List<LetterDocument>>>());

      ctrl.addListener(() => states.add(ctrl.state.runtimeType));
      await ctrl.load();

      expect(states.first.toString(), contains('Loading'));
      expect(ctrl.state, isA<Success<List<LetterDocument>>>());
      final s = ctrl.state as Success<List<LetterDocument>>;
      expect(s.fromCache, isFalse);
      expect(s.data.length, 1);
      expect(s.data.first.id, 'DOC-1');
    });

    test('2. Repository falls back to cached documents when offline', () async {
      var offline = false;
      final mock = MockClient((req) async {
        if (offline) throw http.ClientException('No network');
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': [
              {
                'id': 'DOC-CACHED',
                'regNumber': '002/E/PM/HIMATIF/UNTIDAR/2026',
                'title': 'Surat Tersimpan Cache',
                'type': 'Peminjaman Fasilitas / Alat',
                'eventName': 'LKMM-PD',
                'location': 'Ruang Seminar FT',
                'eventDate': 'Minggu, 15 November 2026',
                'eventTime': '09.00 - 12.00 WIB',
                'submitterName': 'Ahmad Izzuddin',
                'contactPerson': '6285184709553',
                'status': 'disetujui',
                'qrToken': 'uuid-cache',
                'dispositionNote': 'ACC',
              }
            ],
          }),
          200,
        );
      });

      final repo = ValidInRepository(
        api: ApiClient(httpClient: mock),
        store: InMemoryKeyValueStore(),
        tokens: InMemoryTokenStore(),
      );
      final ctrl = DocumentsController(repo);

      await ctrl.load();
      expect((ctrl.state as Success<List<LetterDocument>>).fromCache, isFalse);

      offline = true;
      await ctrl.load();
      expect(ctrl.state, isA<Success<List<LetterDocument>>>());
      final cachedState = ctrl.state as Success<List<LetterDocument>>;
      expect(cachedState.fromCache, isTrue);
      expect(cachedState.savedAt, isNotNull);
      expect(cachedState.data.single.id, 'DOC-CACHED');
    });

    test('3. ApiClient maps HTTP status codes to typed ApiException subclasses',
        () async {
      int nextStatus = 403;
      final mock = MockClient((req) async {
        if (nextStatus == 429) {
          return http.Response(
            jsonEncode({'message': 'Tunggu sebentar'}),
            429,
            headers: {'retry-after': '45'},
          );
        }
        if (nextStatus == 409) {
          return http.Response(
            jsonEncode({
              'message': 'Jadwal bentrok',
              'errors': {
                'eventTime': ['Slot 08.00 - 10.00 sudah dipesan']
              }
            }),
            409,
          );
        }
        return http.Response(
          jsonEncode({'message': 'Status $nextStatus'}),
          nextStatus,
        );
      });

      final client = ApiClient(httpClient: mock);

      await expectLater(
        () => client.get('/documents'),
        throwsA(isA<ForbiddenException>()),
      );

      nextStatus = 404;
      await expectLater(
        () => client.get('/documents/unknown'),
        throwsA(isA<NotFoundException>()),
      );

      nextStatus = 409;
      await expectLater(
        () => client.post('/documents', {}),
        throwsA(isA<ConflictException>()),
      );

      nextStatus = 429;
      try {
        await client.post('/auth/login', {}, protected: false);
        fail('Expected RateLimitException');
      } on RateLimitException catch (e) {
        expect(e.retryAfterSeconds, 45);
      }

      nextStatus = 502;
      await expectLater(
        () => client.get('/documents'),
        throwsA(isA<ServerException>()),
      );
    });

    test(
        '4. Login saves token in TokenStore and 401 triggers onUnauthorized clearing session',
        () async {
      var revokeToken = false;
      final tokenStore = InMemoryTokenStore();
      final kvStore = InMemoryKeyValueStore();

      final mock = MockClient((req) async {
        if (req.url.path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': {
                'token': 'tok-secret-123',
                'user': {
                  'role': 'sekretaris',
                  'name': 'Hanif Abdillah Alatas',
                  'idNum': '2420506041',
                  'dept': 'HIMATIF FT UNTIDAR',
                }
              }
            }),
            200,
          );
        }
        if (revokeToken) {
          return http.Response(
            jsonEncode({'message': 'Sesi tidak valid, silakan login kembali.'}),
            401,
          );
        }
        return http.Response(jsonEncode({'data': []}), 200);
      });

      final repo = ValidInRepository(
        api: ApiClient(httpClient: mock),
        store: kvStore,
        tokens: tokenStore,
      );
      final auth = AuthController(repo);

      final ok =
          await auth.login(identifier: '2420506041', password: '123456');
      expect(ok, isTrue);
      expect(auth.loggedIn, isTrue);
      expect(await tokenStore.readToken(), 'tok-secret-123');

      revokeToken = true;
      await expectLater(
        () => repo.api.get('/auth/me', protected: true),
        throwsA(isA<UnauthorizedException>()),
      );

      expect(auth.loggedIn, isFalse);
      expect(await tokenStore.readToken(), isNull);
    });

    test(
        '5. SubmissionController maps 422 & 409 errors per field without queueing',
        () async {
      final mock = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'status': 'error',
            'message': 'Jadwal ruangan bentrok.',
            'errors': {
              'eventTime': ['Slot waktu bentrok dengan surat 026.a.'],
              'location': ['Ruangan sedang dipakai.'],
            }
          }),
          409,
        );
      });

      final repo = ValidInRepository(
        api: ApiClient(httpClient: mock)..token = 'valid-token',
        store: InMemoryKeyValueStore(),
        tokens: InMemoryTokenStore(),
      );
      final subCtrl = SubmissionController(repo);

      final res = await subCtrl.submit(_sampleDraft());
      expect(res, isNotNull);
      expect(res!.isError, isTrue);
      expect(subCtrl.fieldErrors['eventTime'], contains('bentrok'));
      expect(subCtrl.fieldErrors['location'], contains('Ruangan'));
      expect(subCtrl.pendingCount, 0);
    });

    test(
        '6. Offline submission queues draft with client_ref, syncPending handles sent + conflict, and retry is idempotent (200)',
        () async {
      var offline = true;
      final recordedRefs = <String>{};

      final mock = MockClient((req) async {
        if (offline) throw http.ClientException('Airplane mode');
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final ref = body['client_ref'] as String;

        if (recordedRefs.contains(ref)) {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'alreadyRecorded': true,
              'message': 'Pengajuan sudah tercatat',
              'data': {
                'id': 'DOC-IDEMPOTENT',
                'clientRef': ref,
                'regNumber': body['regNumber'],
                'title': body['title'],
                'type': body['type'],
                'eventName': body['eventName'],
                'location': body['location'],
                'eventDate': body['eventDate'],
                'eventTime': body['eventTime'],
                'submitterName': body['submitterName'],
                'contactPerson': body['contactPerson'],
                'status': 'menunggu_pelaksana',
                'qrToken': 'qr-1',
                'dispositionNote': '',
              }
            }),
            200,
          );
        }

        if ((body['eventTime'] as String).contains('13.00')) {
          return http.Response(
            jsonEncode({
              'status': 'error',
              'message': 'Jadwal ruangan bentrok',
              'errors': {
                'eventTime': ['Bentrok dengan peminjaman lain']
              }
            }),
            409,
          );
        }

        recordedRefs.add(ref);
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'id': 'DOC-CREATED-1',
              'clientRef': ref,
              'regNumber': body['regNumber'],
              'title': body['title'],
              'type': body['type'],
              'eventName': body['eventName'],
              'location': body['location'],
              'eventDate': body['eventDate'],
              'eventTime': body['eventTime'],
              'submitterName': body['submitterName'],
              'contactPerson': body['contactPerson'],
              'status': 'menunggu_pelaksana',
              'qrToken': 'qr-1',
              'dispositionNote': '',
            }
          }),
          201,
        );
      });

      final repo = ValidInRepository(
        api: ApiClient(httpClient: mock)..token = 'tok-1',
        store: InMemoryKeyValueStore(),
        tokens: InMemoryTokenStore(),
      );

      final d1 = _sampleDraft(eventTime: '08.00 - 10.00 WIB');
      final d2 = _sampleDraft(eventTime: '13.00 - 15.00 WIB');

      final r1 = await repo.submitDocument(d1);
      final r2 = await repo.submitDocument(d2);
      expect(r1.outcome, SubmitOutcome.queued);
      expect(r2.outcome, SubmitOutcome.queued);
      expect((await repo.pending()).length, 2);

      // Sync while still offline keeps both in queue
      final offlineReport = await repo.syncPending();
      expect(offlineReport.offline, isTrue);
      expect(offlineReport.remaining, 2);

      // Go online: d1 succeeds (201), d2 conflicts (409 -> retained with lastError)
      offline = false;
      final onlineReport = await repo.syncPending();
      expect(onlineReport.sent, 1);
      expect(onlineReport.failed, 1);
      expect(onlineReport.remaining, 1);

      final remaining = await repo.pending();
      expect(remaining.single.clientRef, d2.clientRef);
      expect(remaining.single.lastError, contains('Bentrok'));

      // Re-sending d1 with identical client_ref returns alreadyRecorded (200)
      final duplicateRes = await repo.submitDocument(d1);
      expect(duplicateRes.outcome, SubmitOutcome.alreadyRecorded);
    });
  });
}
