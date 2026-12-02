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
      'ValidIn Mobile shows LoginScreen via AuthGate when unauthenticated',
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

    await tester.tap(find.text('Daftar Mahasiswa'));
    await tester.pump();
    expect(find.text('Daftar & Masuk Sekarang'), findsOneWidget);
  });

  test('AuthController guest mode switches to publik read-only verify state',
      () {
    final repo = ValidInRepository(
      api: ApiClient(
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      ),
      store: InMemoryKeyValueStore(),
      tokens: InMemoryTokenStore(),
    );
    final auth = AuthController(repo);
    auth.enterGuestVerifyMode();
    expect(auth.isGuestMode, isTrue);
    expect(auth.canEnterApp, isTrue);
    expect(auth.currentRole, 'publik');
  });
}
