class ScheduleValidationResult {
  final bool ok;
  final String message;
  final String field;

  const ScheduleValidationResult({
    required this.ok,
    this.message = '',
    this.field = '',
  });

  static const valid = ScheduleValidationResult(ok: true);
}

class ScheduleValidator {
  static const _monthMap = <String, int>{
    'januari': 1,
    'jan': 1,
    'februari': 2,
    'feb': 2,
    'pebruari': 2,
    'maret': 3,
    'mar': 3,
    'april': 4,
    'apr': 4,
    'mei': 5,
    'juni': 6,
    'jun': 6,
    'juli': 7,
    'jul': 7,
    'agustus': 8,
    'agt': 8,
    'ags': 8,
    'agu': 8,
    'aug': 8,
    'september': 9,
    'sep': 9,
    'sept': 9,
    'oktober': 10,
    'okt': 10,
    'oct': 10,
    'november': 11,
    'nov': 11,
    'nopember': 11,
    'desember': 12,
    'des': 12,
  };

  static const _dayNamesID = <String>[
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const _monthNamesID = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static String formatUpcomingDateID(int daysAhead) {
    final target = DateTime.now().add(Duration(days: daysAhead));
    final dayName = _dayNamesID[(target.weekday - 1).clamp(0, 6)];
    final monthName = _monthNamesID[(target.month - 1).clamp(0, 11)];
    return '$dayName, ${target.day} $monthName ${target.year}';
  }

  static String formatCompactRegNumber(String val) {
    return val
        .trim()
        .replaceAll(RegExp(r'\s*/\s*'), '/')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static String normalizeRegNumberKey(String val) {
    return formatCompactRegNumber(val).toLowerCase();
  }

  static int? parseIndonesianEventEndCode(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty || RegExp(r'menyesuaikan', caseSensitive: false).hasMatch(clean)) {
      return null;
    }
    final yearMatch = RegExp(r'\b(20\d{2})\b').firstMatch(clean);
    final fallbackYear = yearMatch != null ? int.parse(yearMatch.group(1)!) : DateTime.now().year;

    final out = <int>[];
    final re = RegExp(
      r'(\d{1,2})\s*(?:[-–—s/d]+\s*(\d{1,2})\s*)?(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s*(20\d{2})?',
      caseSensitive: false,
    );
    for (final m in re.allMatches(clean)) {
      final day = int.tryParse(m.group(2) ?? m.group(1) ?? '');
      final month = _monthMap[(m.group(3) ?? '').toLowerCase()];
      final year = m.group(4) != null ? int.tryParse(m.group(4)!) : fallbackYear;
      if (day != null && month != null && year != null && day >= 1 && day <= 31) {
        out.add(year * 10000 + month * 100 + day);
      }
    }
    final iso = RegExp(r'\b(20\d{2})-(\d{1,2})-(\d{1,2})\b').firstMatch(clean);
    if (iso != null) {
      final y = int.parse(iso.group(1)!);
      final mo = int.parse(iso.group(2)!);
      final d = int.parse(iso.group(3)!);
      out.add(y * 10000 + mo * 100 + d);
    }
    if (out.isEmpty) return null;
    out.sort();
    return out.last;
  }

  static ({int start, int end})? parseTimeRangeMinutes(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty || RegExp(r'selesai|menyesuaikan', caseSensitive: false).hasMatch(clean)) {
      return null;
    }
    final m = RegExp(r'(\d{1,2})[.:](\d{2})\s*[-–—sampai s/d]+\s*(\d{1,2})[.:](\d{2})')
        .firstMatch(clean);
    if (m == null) return null;
    final sh = int.parse(m.group(1)!);
    final sm = int.parse(m.group(2)!);
    final eh = int.parse(m.group(3)!);
    final em = int.parse(m.group(4)!);
    if (sh > 23 || eh > 23 || sm > 59 || em > 59) return null;
    return (start: sh * 60 + sm, end: eh * 60 + em);
  }

  static bool isDocumentExpired(String status, String eventDate) {
    if (status != 'disetujui') return false;
    final endCode = parseIndonesianEventEndCode(eventDate);
    if (endCode == null) return false;
    final now = DateTime.now();
    final todayCode = now.year * 10000 + now.month * 100 + now.day;
    return endCode < todayCode;
  }

  static ScheduleValidationResult validateEventSchedule(
    String eventDate,
    String eventTime, {
    String? letterDate,
  }) {
    final range = parseTimeRangeMinutes(eventTime);
    if (range != null && range.end <= range.start) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventTime',
        message: 'Jam selesai kegiatan harus setelah jam mulai.',
      );
    }

    final eventCode = parseIndonesianEventEndCode(eventDate);
    if (eventCode != null) {
      final now = DateTime.now();
      final todayCode = now.year * 10000 + now.month * 100 + now.day;
      if (eventCode < todayCode) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'eventDate',
          message:
              'Tanggal kegiatan sudah lewat dari hari ini. Harap isi jadwal kegiatan mendatang.',
        );
      }
      if (letterDate != null && letterDate.trim().isNotEmpty) {
        final letterCode = parseIndonesianEventEndCode(letterDate);
        if (letterCode != null && eventCode < letterCode) {
          return const ScheduleValidationResult(
            ok: false,
            field: 'eventDate',
            message:
                'Tanggal kegiatan tidak boleh lebih awal dari tanggal pembuatan surat.',
          );
        }
      }
    }
    return ScheduleValidationResult.valid;
  }
}
