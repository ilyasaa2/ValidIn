import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:validin_mobile/screens/submit_screen.dart';
import 'package:validin_mobile/services/local_store.dart';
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
      expect(PhoneUtils.isValidWhatsApp('0812345678'), isTrue); // 10 -> 11 digits
      expect(PhoneUtils.isValidWhatsApp('6281234567'), isTrue); // 10 digits
      expect(PhoneUtils.isValidWhatsApp('628123456789012'), isTrue); // 15 digits
      expect(PhoneUtils.isValidWhatsApp('08123456789012'), isTrue); // 14 -> 15 digits

      expect(PhoneUtils.isValidWhatsApp('081234567'), isFalse); // 9 digits
      expect(PhoneUtils.isValidWhatsApp('6281234567890123'), isFalse); // 16 digits
      expect(PhoneUtils.isValidWhatsApp('081234567890123'), isFalse); // 15 -> 16 digits
      expect(PhoneUtils.isValidWhatsApp('0211234567'), isFalse); // non-E.164 leading 0
    });

    test('whatsAppInputFormatters strips non-digits before 15-digit limit', () {
      const oldValue = TextEditingValue.empty;
      const pasted = TextEditingValue(text: '+62 851-8470-9553 (Ilyasa)');

      TextEditingValue current = oldValue;
      for (final formatter in PhoneUtils.whatsAppInputFormatters) {
        current = formatter.formatEditUpdate(current,
            current == oldValue ? pasted : current);
      }
      expect(current.text, '6285184709553');
    });
  });

  testWidgets('SubmitScreen WhatsApp field sanitizes pasted input and validates',
      (WidgetTester tester) async {
    final store = LocalStore();
    await tester.pumpWidget(
      MaterialApp(
        home: SubmitScreen(store: store),
      ),
    );

    final waFieldFinder = find.widgetWithText(TextFormField, '6285184709553');
    expect(waFieldFinder, findsOneWidget);

    await tester.enterText(waFieldFinder, '+62 812-3456-7890');
    await tester.pump();
    expect(find.text('6281234567890'), findsOneWidget);
  });
}
