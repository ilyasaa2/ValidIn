import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:validin_mobile/core/api_client.dart';
import 'package:validin_mobile/data/stores.dart';
import 'package:validin_mobile/data/validin_repository.dart';
import 'package:validin_mobile/main.dart';
import 'package:validin_mobile/screens/login_screen.dart';
import 'package:validin_mobile/state/auth_controller.dart';

void main() {
  testWidgets(
      'ValidIn Mobile shows LoginScreen (login-only with demo accounts) via AuthGate when unauthenticated',
      (WidgetTester tester) async {
    final mockHttp = MockClient(
      (_) async => http.Response(jsonEncode({'data': []}), 200),
    );
    final repo = ValidInRepository(
      api: ApiClient(httpClient: mockHttp),
      store: InMemoryKeyValueStore(),
      tokens: InMemoryTokenStore(),
    );

    await tester.pumpWidget(ValidInMobileApp(repository: repo));
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('ValidIn FT UNTIDAR'), findsOneWidget);
    expect(find.text('Masuk ke Aplikasi'), findsOneWidget);
    expect(find.text('Daftar Mahasiswa'), findsNothing);
    final demoChip = find.text('Admin FT (Kelola Akun) (ADMIN01)');
    expect(demoChip, findsOneWidget);
    await tester.ensureVisible(demoChip);
    await tester.pumpAndSettle();
    await tester.tap(demoChip);
    await tester.pump();
    expect(find.text('ADMIN01'), findsOneWidget);
  });

  test('AuthController enforces admin-only account creation and supports guest mode',
      () async {
    final mockHttp = MockClient((req) async {
      if (req.url.path.endsWith('/auth/login')) {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'token': 'admin-jwt-token',
              'user': {
                'id': 'usr-admin',
                'role': 'admin',
                'name': 'Administrator ValidIn FT',
                'idNum': 'ADMIN01',
                'title': 'Administrator FT',
                'dept': 'Fakultas Teknik UNTIDAR',
              }
            }
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/admin/users')) {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'user': {
                'id': 'usr-new-1',
                'role': 'sekretaris',
                'name': 'Panitia Baru',
                'idNum': '2605060099',
                'title': 'Sekretaris Panitia',
                'dept': 'Mahasiswa FT UNTIDAR',
              }
            }
          }),
          201,
        );
      }
      return http.Response('{}', 200);
    });

    final repo = ValidInRepository(
      api: ApiClient(httpClient: mockHttp),
      store: InMemoryKeyValueStore(),
      tokens: InMemoryTokenStore(),
    );
    final auth = AuthController(repo);

    final unauthCreate = await auth.adminCreateUser(
      name: 'Panitia Baru',
      idNum: '2605060099',
      password: 'password123',
    );
    expect(unauthCreate, isNull);
    expect(auth.errorMessage, contains('Administrator'));

    final loggedIn = await auth.login(identifier: 'ADMIN01', password: '123456');
    expect(loggedIn, isTrue);
    expect(auth.currentRole, 'admin');

    final emojiNameCreate = await auth.adminCreateUser(
      name: 'Panitia Baru 🔥',
      idNum: '2605060098',
      password: 'password123',
    );
    expect(emojiNameCreate, isNull);
    expect(auth.fieldErrors['name'], isNotNull);

    final emojiPassCreate = await auth.adminCreateUser(
      name: 'Panitia Baru',
      idNum: '2605060098',
      password: 'pass😎123',
    );
    expect(emojiPassCreate, isNull);
    expect(auth.fieldErrors['password'], isNotNull);

    final created = await auth.adminCreateUser(
      name: 'Dr. Panitia Baru, S.T., M.T.',
      idNum: '2605060099',
      password: 'Password@123',
    );
    expect(created, isNotNull);
    expect(created!.idNum, '2605060099');

    await auth.logout();
    auth.enterGuestVerifyMode();
    expect(auth.isGuestMode, isTrue);
    expect(auth.canEnterApp, isTrue);
    expect(auth.currentRole, 'publik');
  });
}
