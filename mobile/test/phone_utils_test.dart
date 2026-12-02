import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:validin_mobile/core/api_client.dart';
import 'package:validin_mobile/data/stores.dart';
import 'package:validin_mobile/data/validin_repository.dart';
import 'package:validin_mobile/screens/submit_screen.dart';
import 'package:validin_mobile/state/auth_controller.dart';
import 'package:validin_mobile/state/documents_controller.dart';
import 'package:validin_mobile/state/submission_controller.dart';
import 'package:validin_mobile/utils/phone_utils.dart';

void main() {
  group('PhoneUtils', () {
    test('sanitizeDigits strips spaces, plus, hyphens, and letters', () {
      expect(PhoneUtils.sanitizeDigits('+62 851-8470-9553'), '6285184709553');
      expect(
          PhoneUtils.sanitizeDigits('+62 851-8470-9553 (Ilyasa)'), '6285184709553');
      expect(PhoneUtils.sanitizeDigits('0851 8470-9553'), '085184709553');
      expect(PhoneUtils.sanitizeDigits('abc123def'), '123');
    });

    test('normalizeWhatsAppNumber converts leading 08 to 628', () {
      expect(
          PhoneUtils.normalizeWhatsAppNumber('085184709553'), '6285184709553');
      expect(PhoneUtils.normalizeWhatsAppNumber('0851-8470-9553'),
          '6285184709553');
      expect(PhoneUtils.normalizeWhatsAppNumber('6285184709553'),
          '6285184709553');
      expect(PhoneUtils.normalizeWhatsAppNumber('+62 851-8470-9553'),
          '6285184709553');
    });

    test('isValidWhatsApp enforces E.164 10-15 digits after normalization', () {
      expect(PhoneUtils.isValidWhatsApp('0812345678'), isTrue);
      expect(PhoneUtils.isValidWhatsApp('6281234567'), isTrue);
      expect(PhoneUtils.isValidWhatsApp('628123456789012'), isTrue);
      expect(PhoneUtils.isValidWhatsApp('08123456789012'), isTrue);

      expect(PhoneUtils.isValidWhatsApp('081234567'), isFalse);
      expect(PhoneUtils.isValidWhatsApp('6281234567890123'), isFalse);
      expect(PhoneUtils.isValidWhatsApp('081234567890123'), isFalse);
      expect(PhoneUtils.isValidWhatsApp('0211234567'), isFalse);
    });

    test('whatsAppInputFormatters strips non-digits before 15-digit limit', () {
      const oldValue = TextEditingValue.empty;
      const pasted = TextEditingValue(text: '+62 851-8470-9553 (Ilyasa)');

      TextEditingValue current = oldValue;
      for (final formatter in PhoneUtils.whatsAppInputFormatters) {
        current = formatter.formatEditUpdate(
            current, current == oldValue ? pasted : current);
      }
      expect(current.text, '6285184709553');
    });
  });

  testWidgets('SubmitScreen WhatsApp field sanitizes pasted input and validates',
      (WidgetTester tester) async {
    final mockClient = MockClient(
      (_) async => http.Response(jsonEncode({'data': []}), 200),
    );
    final repo = ValidInRepository(
      api: ApiClient(httpClient: mockClient),
      store: InMemoryKeyValueStore(),
      tokens: InMemoryTokenStore(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthController(repo)..restore()),
          ChangeNotifierProvider(create: (_) => DocumentsController(repo)),
          ChangeNotifierProvider(create: (_) => SubmissionController(repo)),
        ],
        child: const MaterialApp(
          home: SubmitScreen(),
        ),
      ),
    );
    await tester.pump();

    final waFieldFinder = find.byKey(const Key('whatsapp_field'));
    expect(waFieldFinder, findsOneWidget);

    await tester.enterText(waFieldFinder, '+62 812-3456-7890');
    await tester.pump();
    expect(find.text('6281234567890'), findsOneWidget);
  });
}
