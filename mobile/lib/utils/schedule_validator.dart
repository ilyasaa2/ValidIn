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

  static const romanMonths = <String>[
    'I',
    'II',
    'III',
    'IV',
    'V',
    'VI',
    'VII',
    'VIII',
    'IX',
    'X',
    'XI',
    'XII',
  ];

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

  /// Memastikan angka tahun, bulan, dan tanggal benar-benar ada di kalender.
  static bool isRealCalendarDate(int year, int month, int day) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return false;
    final dt = DateTime(year, month, day);
    return dt.year == year && dt.month == month && dt.day == day;
  }

  /// Memformat DateTime menjadi "Hari, DD Bulan YYYY" dalam bahasa Indonesia.
  static String formatCalendarDateID(DateTime target) {
    final dayName = _dayNamesID[(target.weekday - 1).clamp(0, 6)];
    final monthName = _monthNamesID[(target.month - 1).clamp(0, 11)];
    return '$dayName, ${target.day} $monthName ${target.year}';
  }

  static String formatUpcomingDateID(int daysAhead) {
    return formatCalendarDateID(DateTime.now().add(Duration(days: daysAhead)));
  }

  static DateTime? parseFirstDate(String raw) {
    final clean = raw.trim();
    final iso = RegExp(r'\b(20\d{2})-(\d{1,2})-(\d{1,2})\b').firstMatch(clean);
    if (iso != null) {
      final y = int.parse(iso.group(1)!);
      final mo = int.parse(iso.group(2)!);
      final d = int.parse(iso.group(3)!);
      if (isRealCalendarDate(y, mo, d)) return DateTime(y, mo, d);
    }
    final re = RegExp(
      r'(\d{1,2})\s+(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s+(20\d{2})',
      caseSensitive: false,
    ).firstMatch(clean);
    if (re != null) {
      final d = int.tryParse(re.group(1)!);
      final mo = _monthMap[re.group(2)!.toLowerCase()];
      final y = int.tryParse(re.group(3)!);
      if (d != null && mo != null && y != null && isRealCalendarDate(y, mo, d)) {
        return DateTime(y, mo, d);
      }
    }
    return null;
  }

  static String formatTimeRangeWib({
    required int startHour,
    required int startMinute,
    int? endHour,
    int? endMinute,
    bool untilDone = false,
  }) {
    final startStr =
        '${startHour.toString().padLeft(2, '0')}.${startMinute.toString().padLeft(2, '0')}';
    if (untilDone || endHour == null || endMinute == null) {
      return '$startStr WIB - selesai';
    }
    final endStr =
        '${endHour.toString().padLeft(2, '0')}.${endMinute.toString().padLeft(2, '0')}';
    return '$startStr - $endStr WIB';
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
    if (clean.isEmpty ||
        RegExp(r'menyesuaikan', caseSensitive: false).hasMatch(clean)) {
      return null;
    }
    final yearMatch = RegExp(r'\b(20\d{2})\b').firstMatch(clean);
    final fallbackYear =
        yearMatch != null ? int.parse(yearMatch.group(1)!) : DateTime.now().year;

    final out = <int>[];
    final re = RegExp(
      r'(\d{1,2})\s*(?:[-–—s/d]+\s*(\d{1,2})\s*)?(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s*(20\d{2})?',
      caseSensitive: false,
    );
    for (final m in re.allMatches(clean)) {
      final d1 = int.tryParse(m.group(1) ?? '');
      final d2 = m.group(2) != null ? int.tryParse(m.group(2)!) : null;
      final month = _monthMap[(m.group(3) ?? '').toLowerCase()];
      final year = m.group(4) != null ? int.tryParse(m.group(4)!) : fallbackYear;
      final endDay = d2 ?? d1;
      if (d1 != null &&
          endDay != null &&
          month != null &&
          year != null &&
          isRealCalendarDate(year, month, d1) &&
          isRealCalendarDate(year, month, endDay)) {
        out.add(year * 10000 + month * 100 + endDay);
      }
    }
    final iso = RegExp(r'\b(20\d{2})-(\d{1,2})-(\d{1,2})\b').firstMatch(clean);
    if (iso != null) {
      final y = int.parse(iso.group(1)!);
      final mo = int.parse(iso.group(2)!);
      final d = int.parse(iso.group(3)!);
      if (isRealCalendarDate(y, mo, d)) {
        out.add(y * 10000 + mo * 100 + d);
      }
    }
    if (out.isEmpty) return null;
    out.sort();
    return out.last;
  }

  /// Memvalidasi tanggal kalender nyata serta kesesuaian nama hari Indonesia.
  static ScheduleValidationResult validateStrictCalendarDate(String rawInput) {
    final clean = rawInput.trim();
    if (clean.isEmpty) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventDate',
        message: 'Hari dan tanggal pelaksanaan wajib diisi.',
      );
    }
    if (RegExp(r'menyesuaikan', caseSensitive: false).hasMatch(clean)) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventDate',
        message: 'Tanggal pelaksanaan harus berupa tanggal kalender yang pasti.',
      );
    }

    final yearMatch = RegExp(r'\b(20\d{2})\b').firstMatch(clean);
    final fallbackYear =
        yearMatch != null ? int.parse(yearMatch.group(1)!) : DateTime.now().year;
    final parsedList = <DateTime>[];

    final re = RegExp(
      r'(?:(minggu|senin|selasa|rabu|kamis|jumat|sabtu)\s*(?:,\s*)?)?(\d{1,2})\s*(?:[-–—s/d]+\s*(\d{1,2})\s*)?(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s*(20\d{2})?',
      caseSensitive: false,
    );
    for (final m in re.allMatches(clean)) {
      final dayNameRaw = m.group(1)?.toLowerCase();
      final d1 = int.tryParse(m.group(2) ?? '');
      final d2 = m.group(3) != null ? int.tryParse(m.group(3)!) : null;
      final month = _monthMap[(m.group(4) ?? '').toLowerCase()];
      final year = m.group(5) != null ? int.tryParse(m.group(5)!) : fallbackYear;

      if (d1 == null ||
          month == null ||
          year == null ||
          !isRealCalendarDate(year, month, d1) ||
          (d2 != null && !isRealCalendarDate(year, month, d2))) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'eventDate',
          message:
              'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.',
        );
      }

      if (dayNameRaw != null) {
        final actualDay =
            _dayNamesID[(DateTime(year, month, d1).weekday - 1).clamp(0, 6)]
                .toLowerCase();
        if (dayNameRaw != actualDay) {
          return const ScheduleValidationResult(
            ok: false,
            field: 'eventDate',
            message:
                'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.',
          );
        }
      }
      parsedList.add(DateTime(year, month, d2 ?? d1));
    }

    final leadingDaysMatch =
        RegExp(r'^([A-Za-z,\s]+?),\s*(?=\d)').firstMatch(clean);
    if (leadingDaysMatch != null && parsedList.isNotEmpty) {
      final dayTokens = RegExp(
        r'\b(minggu|senin|selasa|rabu|kamis|jumat|sabtu)\b',
        caseSensitive: false,
      )
          .allMatches(leadingDaysMatch.group(1)!)
          .map((e) => e.group(1)!.toLowerCase())
          .toList();
      if (dayTokens.isNotEmpty && dayTokens.length <= parsedList.length) {
        for (var i = 0; i < dayTokens.length; i++) {
          final actualDay =
              _dayNamesID[(parsedList[i].weekday - 1).clamp(0, 6)]
                  .toLowerCase();
          if (dayTokens[i] != actualDay) {
            return const ScheduleValidationResult(
              ok: false,
              field: 'eventDate',
              message:
                  'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.',
            );
          }
        }
      }
    }

    final iso = RegExp(r'\b(20\d{2})-(\d{1,2})-(\d{1,2})\b').firstMatch(clean);
    if (iso != null) {
      final y = int.parse(iso.group(1)!);
      final mo = int.parse(iso.group(2)!);
      final d = int.parse(iso.group(3)!);
      if (!isRealCalendarDate(y, mo, d)) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'eventDate',
          message:
              'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.',
        );
      }
      parsedList.add(DateTime(y, mo, d));
    }

    if (parsedList.isEmpty) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventDate',
        message:
            'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.',
      );
    }
    return ScheduleValidationResult.valid;
  }

  /// Memvalidasi waktu format 24 jam (00.00 - 23.59 WIB) dan jam selesai > mulai.
  static ScheduleValidationResult validateStrictTimeRange(String rawInput) {
    final clean = rawInput.trim();
    if (clean.isEmpty) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventTime',
        message: 'Waktu pelaksanaan kegiatan wajib diisi.',
      );
    }

    final untilDone = RegExp(
      r'^(\d{1,2})[:.](\d{2})\s*(?:WIB\s*)?(?:[-–—]|s\.?\s*d\.?|sampai(?:\s+dengan)?)\s*selesai$',
      caseSensitive: false,
    ).firstMatch(clean);
    if (untilDone != null) {
      final sh = int.parse(untilDone.group(1)!);
      final sm = int.parse(untilDone.group(2)!);
      if (sh < 0 || sh > 23 || sm < 0 || sm > 59) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'eventTime',
          message:
              'Jam mulai tidak valid: Wajib dalam rentang 00.00 - 23.59 WIB.',
        );
      }
      return ScheduleValidationResult.valid;
    }

    final m = RegExp(
          r'^(\d{1,2})[:.](\d{2})\s*[-–—]\s*(\d{1,2})[:.](\d{2})(?:\s*WIB)?$',
          caseSensitive: false,
        ).firstMatch(clean) ??
        RegExp(
          r'(\d{1,2})[:.](\d{2})\s*(?:[-–—]|s\.?\s*d\.?)\s*(\d{1,2})[:.](\d{2})',
          caseSensitive: false,
        ).firstMatch(clean);
    if (m == null) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventTime',
        message:
            'Format waktu tidak valid. Gunakan format 24 jam (00.00 - 23.59 WIB).',
      );
    }
    final sh = int.parse(m.group(1)!);
    final sm = int.parse(m.group(2)!);
    final eh = int.parse(m.group(3)!);
    final em = int.parse(m.group(4)!);
    if (sh < 0 || sh > 23 || eh < 0 || eh > 23 || sm < 0 || sm > 59 || em < 0 || em > 59) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventTime',
        message:
            'Jam kegiatan tidak valid: Wajib dalam rentang 00.00 - 23.59 WIB.',
      );
    }
    if (eh * 60 + em <= sh * 60 + sm) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventTime',
        message: 'Jam selesai kegiatan harus setelah jam mulai.',
      );
    }
    return ScheduleValidationResult.valid;
  }

  /// Memvalidasi pola resmi nomor surat HIMATIF & sinkronisasi bulan Romawi/tahun.
  static ScheduleValidationResult validateOfficialRegNumber(
    String regNumber, {
    String? letterDate,
  }) {
    final clean = formatCompactRegNumber(regNumber);
    if (clean.isEmpty) return ScheduleValidationResult.valid;
    final match = RegExp(
      r'^(\d{3}(?:\.[A-Za-z0-9]{1,2})?)/([A-Za-z]{1,4})/([A-Za-z]{2,4})/HIMATIF/UNTIDAR/(I|II|III|IV|V|VI|VII|VIII|IX|X|XI|XII)/(\d{4})$',
      caseSensitive: false,
    ).firstMatch(clean);
    if (match == null) {
      return ScheduleValidationResult(
        ok: false,
        field: 'regNumber',
        message:
            'Nomor surat "$clean" tidak valid. Gunakan pola resmi 3 digit: XXX/E/PH/HIMATIF/UNTIDAR/ROMAWI/TAHUN.',
      );
    }
    final parsedLetterDate =
        (letterDate != null && letterDate.trim().isNotEmpty)
            ? (parseFirstDate(letterDate) ?? DateTime.now())
            : DateTime.now();
    final expectedRoman = romanMonths[(parsedLetterDate.month - 1).clamp(0, 11)];
    final expectedYear = parsedLetterDate.year;
    final actualRoman = match.group(4)!.toUpperCase();
    final actualYear = int.tryParse(match.group(5)!) ?? 0;

    if (actualRoman != expectedRoman || actualYear != expectedYear) {
      final refLabel = (letterDate != null && letterDate.trim().isNotEmpty)
          ? letterDate.trim()
          : formatCalendarDateID(parsedLetterDate);
      return ScheduleValidationResult(
        ok: false,
        field: 'regNumber',
        message:
            'Bulan Romawi/tahun pada nomor surat ("/$actualRoman/$actualYear") tidak cocok dengan tanggal pembuatan surat ($refLabel): wajib "/$expectedRoman/$expectedYear".',
      );
    }
    return ScheduleValidationResult.valid;
  }

  /// Memastikan teks dokumen resmi bebas emoji, simbol non-standar, atau karakter kontrol/tak terlihat.
  static ScheduleValidationResult validateCleanFormalText(
    String value, {
    bool allowNewlines = false,
  }) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return ScheduleValidationResult.valid;
    final controlOrHiddenRe = allowNewlines
        ? RegExp(
            r'[\u0000-\u0009\u000B\u000C\u000E-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]',
          )
        : RegExp(
            r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]',
          );
    if (controlOrHiddenRe.hasMatch(value)) {
      return const ScheduleValidationResult(
        ok: false,
        message:
            'mengandung emoji, karakter tak terlihat, atau karakter kontrol yang tidak diperbolehkan pada dokumen resmi.',
      );
    }
    final normalized = allowNewlines
        ? trimmed.replaceAll('\r\n', '\n')
        : trimmed.replaceAll(RegExp(r'\s+'), ' ');
    final allowedRe = allowNewlines
        ? RegExp(r'''^[A-Za-z0-9\u00C0-\u024F \n.,;:()\/\-–—&'+%"]+$''')
        : RegExp(r'''^[A-Za-z0-9\u00C0-\u024F .,;:()\/\-–—&'+%"]+$''');
    if (!allowedRe.hasMatch(normalized)) {
      return const ScheduleValidationResult(
        ok: false,
        message:
            'mengandung emoji atau simbol tidak standar. Gunakan huruf, angka, dan tanda baca resmi saja.',
      );
    }
    return ScheduleValidationResult.valid;
  }

  /// Menolak teks tidak formal/asal-asalan serta emoji/karakter non-standar pada kolom surat.
  static ScheduleValidationResult validateFormalLetterFields({
    required String title,
    required String eventName,
    String? destination,
    required String location,
    String? borrowedItems,
    String? contactName,
    String? participantName,
    String? participantNim,
  }) {
    int countWords(String s) => s
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length >= 2)
        .length;
    bool hasRepeatNoise(String s) => RegExp(r'(.)\1{4,}').hasMatch(s);

    if (destination != null) {
      final cleanDest = destination.trim();
      final destChar = validateCleanFormalText(destination);
      if (!destChar.ok) {
        return ScheduleValidationResult(
          ok: false,
          field: 'destination',
          message: 'Tujuan surat ${destChar.message}',
        );
      }
      final hasRecipientCue = RegExp(
        r'\b(yth|dekan|wakil|rektor|kepala|ketua|pembina|dosen|pengelola|laboran|bapak|ibu|unit|bagian|fakultas|universitas|tidar|untidar|himatif|ormawa|ft|satpam|keamanan)\b',
        caseSensitive: false,
      ).hasMatch(cleanDest);
      if (cleanDest.length < 10 ||
          countWords(cleanDest) < 2 ||
          !hasRecipientCue ||
          hasRepeatNoise(cleanDest)) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'destination',
          message:
              'Tujuan surat harus mencantumkan sapaan/jabatan resmi kampus (mis. Yth. Dekan Fakultas Teknik Universitas Tidar).',
        );
      }
    }

    final titleChar = validateCleanFormalText(title);
    if (!titleChar.ok) {
      return ScheduleValidationResult(
        ok: false,
        field: 'title',
        message: 'Perihal surat ${titleChar.message}',
      );
    }
    final cleanTitle = title.trim();
    if (cleanTitle.length < 10 ||
        countWords(cleanTitle) < 3 ||
        hasRepeatNoise(cleanTitle)) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'title',
        message:
            'Perihal surat harus jelas dan formal (minimal 10 karakter dan 3 kata bermakna).',
      );
    }

    final eventChar = validateCleanFormalText(eventName);
    if (!eventChar.ok) {
      return ScheduleValidationResult(
        ok: false,
        field: 'eventName',
        message: 'Nama kegiatan ${eventChar.message}',
      );
    }
    final cleanEvent = eventName.trim();
    if (cleanEvent.length < 8 ||
        countWords(cleanEvent) < 2 ||
        hasRepeatNoise(cleanEvent)) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'eventName',
        message:
            'Nama kegiatan harus lengkap dan jelas (minimal 8 karakter dan 2 kata).',
      );
    }

    final locChar = validateCleanFormalText(location);
    if (!locChar.ok) {
      return ScheduleValidationResult(
        ok: false,
        field: 'location',
        message: 'Tempat/lokasi ${locChar.message}',
      );
    }
    final cleanLoc = location.trim();
    final hasVenueCue = RegExp(
      r'\b(gedung|ruang|ruangan|kelas|auditorium|lab|laboratorium|aula|ft|untidar|kampus|lapangan|taman|lantai|hall|masjid|perpustakaan|sekretariat|himatif|pendopo|gsg|pos|e\.?\d+|r\.?\d+)\b',
      caseSensitive: false,
    ).hasMatch(cleanLoc);
    if (cleanLoc.length < 6 ||
        (!hasVenueCue && countWords(cleanLoc) < 2) ||
        hasRepeatNoise(cleanLoc)) {
      return const ScheduleValidationResult(
        ok: false,
        field: 'location',
        message:
            'Tempat/lokasi harus berupa ruangan atau lokasi kegiatan resmi yang valid (mis. Gedung FT 03 Ruang Kelas E.03.3.04).',
      );
    }

    if (borrowedItems != null) {
      final itemsChar = validateCleanFormalText(borrowedItems);
      if (!itemsChar.ok) {
        return ScheduleValidationResult(
          ok: false,
          field: 'borrowedItems',
          message: 'Rincian permohonan ${itemsChar.message}',
        );
      }
      final cleanItems = borrowedItems.trim();
      if (cleanItems.length < 8 ||
          countWords(cleanItems) < 2 ||
          hasRepeatNoise(cleanItems)) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'borrowedItems',
          message:
              'Keterangan/rincian permohonan harus jelas dan formal (minimal 8 karakter dan 2 kata).',
        );
      }
    }

    if (contactName != null && contactName.trim().isNotEmpty) {
      final cleanCp = contactName.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]').hasMatch(contactName) ||
          !RegExp(r"^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .,'-]*[A-Za-z\u00C0-\u024F.]$")
              .hasMatch(cleanCp) ||
          cleanCp.length < 2 ||
          cleanCp.length > 80) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'contactName',
          message:
              'Nama narahubung CP hanya boleh berisi huruf alfabet yang valid (tanpa emoji, angka, atau karakter aneh).',
        );
      }
    }

    if (participantName != null && participantName.trim().isNotEmpty) {
      final cleanPart = participantName.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]').hasMatch(participantName) ||
          !RegExp(r"^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .,'-]*[A-Za-z\u00C0-\u024F.]$")
              .hasMatch(cleanPart) ||
          cleanPart.length < 3 ||
          cleanPart.length > 100) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'participantName',
          message:
              'Nama mahasiswa yang diizinkan hanya boleh berisi huruf alfabet yang valid (tanpa emoji, angka, atau karakter aneh).',
        );
      }
    }

    if (participantNim != null && participantNim.trim().isNotEmpty) {
      final cleanNim = participantNim.replaceAll(RegExp(r'[\s.\-]'), '');
      if (!RegExp(r'^[0-9]{10}$').hasMatch(cleanNim)) {
        return const ScheduleValidationResult(
          ok: false,
          field: 'participantNim',
          message: 'NPM mahasiswa yang diizinkan harus tepat 10 digit angka.',
        );
      }
    }

    return ScheduleValidationResult.valid;
  }

  static ({int start, int end})? parseTimeRangeMinutes(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty ||
        RegExp(r'selesai|menyesuaikan', caseSensitive: false).hasMatch(clean)) {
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
    final strictTime = validateStrictTimeRange(eventTime);
    if (!strictTime.ok) return strictTime;

    final strictDate = validateStrictCalendarDate(eventDate);
    if (!strictDate.ok) return strictDate;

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
