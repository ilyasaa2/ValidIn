import 'package:flutter/services.dart';

/// Utilities for WhatsApp phone input sanitization, E.164 validation,
/// and Indonesian local prefix normalization (`08` -> `628`).
class PhoneUtils {
  static final RegExp _nonDigitsRegex = RegExp(r'\D');
  static final RegExp _e164Regex = RegExp(r'^[1-9][0-9]{9,14}$');

  /// Input formatters that strip non-numeric characters (including pasted `+`, `-`, spaces)
  /// before enforcing the 15-digit E.164 maximum length.
  static final List<TextInputFormatter> whatsAppInputFormatters = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(15),
  ];

  /// Removes every non-digit character from [value].
  static String sanitizeDigits(String value) {
    return value.replaceAll(_nonDigitsRegex, '');
  }

  /// Normalizes a leading `08` prefix to `628` after stripping non-digits.
  static String normalizeWhatsAppNumber(String value) {
    final digits = sanitizeDigits(value);
    if (digits.isEmpty) return '';
    if (digits.startsWith('08')) {
      return '628${digits.substring(2)}';
    }
    return digits;
  }

  /// Validates that [value] contains 10–15 digits and satisfies E.164 after normalization.
  static bool isValidWhatsApp(String value) {
    final digits = sanitizeDigits(value);
    if (digits.length < 10 || digits.length > 15) return false;
    final normalized = normalizeWhatsAppNumber(digits);
    return _e164Regex.hasMatch(normalized);
  }

  /// Form field validator for WhatsApp contact numbers.
  static String? validateWhatsAppField(String? value) {
    final digits = sanitizeDigits(value ?? '');
    if (digits.isEmpty) return 'Wajib diisi';
    if (digits.length < 10 || digits.length > 15) {
      return 'Harus 10–15 digit angka';
    }
    final normalized = normalizeWhatsAppNumber(digits);
    if (!_e164Regex.hasMatch(normalized)) {
      return 'Format nomor tidak sesuai E.164';
    }
    return null;
  }
}
