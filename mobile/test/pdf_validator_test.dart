import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:validin_mobile/utils/pdf_validator.dart';

void main() {
  Uint8List bytesOf(String s) => Uint8List.fromList(latin1.encode(s));

  test('rejects non-pdf extension and fake header', () {
    final extCheck = validatePdfBytes(
      bytesOf('%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n%%EOF   '),
      'gambar.png',
    );
    expect(extCheck.ok, isFalse);
    expect(extCheck.message, contains('.pdf'));

    final fakeHeader = validatePdfBytes(
      bytesOf('<html><body>Bukan PDF</body></html>                                                  '),
      'palsu.pdf',
    );
    expect(fakeHeader.ok, isFalse);
    expect(fakeHeader.message, contains('%PDF-'));
  });

  test('rejects truncated, encrypted, and javascript pdfs', () {
    final truncated = validatePdfBytes(
      bytesOf('%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n                                     '),
      'terpotong.pdf',
    );
    expect(truncated.ok, isFalse);
    expect(truncated.message, contains('%%EOF'));

    final encrypted = validatePdfBytes(
      bytesOf('%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\ntrailer\n<< /Root 1 0 R /Encrypt 5 0 R >>\n%%EOF'),
      'terkunci.pdf',
    );
    expect(encrypted.ok, isFalse);
    expect(encrypted.message, contains('terenkripsi'));

    final jsPdf = validatePdfBytes(
      bytesOf('%PDF-1.4\n1 0 obj\n<< /Type /Action /S /JavaScript /JS (app.alert(1)) >>\nendobj\n%%EOF'),
      'bahaya.pdf',
    );
    expect(jsPdf.ok, isFalse);
    expect(jsPdf.message, contains('JavaScript'));

    final camScanner = validatePdfBytes(
      bytesOf('%PDF-1.4\n1 0 obj\n<< /Producer (CamScanner) /Type /Catalog >>\nendobj\n%%EOF'),
      'scan.pdf',
    );
    expect(camScanner.ok, isFalse);
    expect(camScanner.message, contains('CamScanner'));

    final sevenPages = validatePdfBytes(
      bytesOf('%PDF-1.4\n1 0 obj\n<< /Type /Pages /Count 7 /Kids [2 0 R] >>\nendobj\n%%EOF'),
      'jurnal.pdf',
    );
    expect(sevenPages.ok, isFalse);
    expect(sevenPages.message, contains('3 halaman'));
  });

  test('accepts valid pdf structure', () {
    final valid = validatePdfBytes(
      bytesOf('%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\ntrailer\n<< /Root 1 0 R >>\n%%EOF'),
      'surat_sah.pdf',
    );
    expect(valid.ok, isTrue);
  });
}
