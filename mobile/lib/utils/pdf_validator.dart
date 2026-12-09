import 'dart:convert';
import 'dart:typed_data';

class PdfValidationResult {
  const PdfValidationResult({required this.ok, this.message = ''});

  final bool ok;
  final String message;
}

/// Validates PDF binary structure and security anomalies before upload.
PdfValidationResult validatePdfBytes(Uint8List bytes, String fileName) {
  if (!fileName.trim().toLowerCase().endsWith('.pdf')) {
    return const PdfValidationResult(
      ok: false,
      message: 'Anomali ekstensi file: Lampiran wajib berformat .pdf.',
    );
  }
  if (bytes.isEmpty || bytes.length < 64) {
    return const PdfValidationResult(
      ok: false,
      message: 'Anomali berkas: PDF kosong, terlalu kecil, atau rusak.',
    );
  }
  if (bytes.length > 5 * 1024 * 1024) {
    return const PdfValidationResult(
      ok: false,
      message: 'Ukuran berkas PDF melebihi batas maksimal 5 MB.',
    );
  }

  final headLen = bytes.length < 64 ? bytes.length : 64;
  final headStr = latin1
      .decode(bytes.sublist(0, headLen), allowInvalid: true)
      .replaceFirst(RegExp(r'^\uFEFF'), '')
      .trimLeft();
  if (!headStr.startsWith('%PDF-')) {
    return const PdfValidationResult(
      ok: false,
      message:
          'Anomali header PDF: Berkas bukan PDF asli (penanda %PDF- tidak ditemukan).',
    );
  }

  final tailStart = bytes.length > 2048 ? bytes.length - 2048 : 0;
  final tailStr = latin1.decode(bytes.sublist(tailStart), allowInvalid: true);
  if (!tailStr.contains('%%EOF')) {
    return const PdfValidationResult(
      ok: false,
      message:
          'Anomali struktur PDF: Berkas rusak atau terpotong (penanda %%EOF tidak ditemukan).',
    );
  }

  final rawAscii = latin1.decode(bytes, allowInvalid: true);
  if (RegExp(r'/Encrypt\s+\d+\s+\d+\s+R\b').hasMatch(rawAscii)) {
    return const PdfValidationResult(
      ok: false,
      message:
          'Anomali keamanan PDF: Berkas terkunci kata sandi/terenkripsi. Buka kunci terlebih dahulu.',
    );
  }
  if (RegExp(r'/(JavaScript|Launch)\b').hasMatch(rawAscii) ||
      RegExp(r'/JS\s*[(<]').hasMatch(rawAscii)) {
    return const PdfValidationResult(
      ok: false,
      message:
          'Anomali keamanan PDF: Berkas mengandung skrip aktif (/JavaScript atau /Launch) yang dilarang.',
    );
  }

  return const PdfValidationResult(ok: true);
}
