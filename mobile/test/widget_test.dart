import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:validin_mobile/main.dart';
import 'package:validin_mobile/screens/login_screen.dart';
import 'package:validin_mobile/services/local_store.dart';

void main() {
  testWidgets('ValidIn Mobile shows LoginScreen by default and supports Guest QR mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ValidInMobileApp());
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('ValidIn FT UNTIDAR'), findsOneWidget);
    expect(find.text('Masuk ke Aplikasi'), findsOneWidget);

    await tester.tap(find.text('Daftar Mahasiswa'));
    await tester.pump();
    expect(find.text('Daftar & Masuk Sekarang'), findsOneWidget);
  });

  test('LocalStore guest mode switches to publik read-only verify state', () {
    final store = LocalStore();
    store.enterGuestVerifyMode();
    expect(store.isGuestMode, isTrue);
    expect(store.canEnterShell, isTrue);
    expect(store.currentRole, 'publik');
  });
}
