import 'package:flutter_test/flutter_test.dart';
import 'package:validin_mobile/utils/schedule_validator.dart';

void main() {
  group('ScheduleValidator state machine checks', () {
    test('normalizes registration numbers case-insensitively without slash spaces', () {
      expect(
        ScheduleValidator.normalizeRegNumberKey('  026.A / E / PM / HIMATIF  '),
        ScheduleValidator.normalizeRegNumberKey('026.a/e/pm/himatif'),
      );
      expect(
        ScheduleValidator.formatCompactRegNumber('  026 / E / PH '),
        '026/E/PH',
      );
    });

    test('rejects past dates and reversed time ranges', () {
      final past = ScheduleValidator.validateEventSchedule(
        'Senin, 10 Maret 2025',
        '08.00 - 11.00 WIB',
        letterDate: '9 Desember 2026',
      );
      expect(past.ok, isFalse);
      expect(past.field, 'eventDate');

      final reversedTime = ScheduleValidator.validateEventSchedule(
        'Minggu, 27 Desember 2027',
        '15.00 - 09.00 WIB',
      );
      expect(reversedTime.ok, isFalse);
      expect(reversedTime.field, 'eventTime');
    });

    test('identifies expired approved documents accurately', () {
      expect(
        ScheduleValidator.isDocumentExpired('disetujui', 'Minggu, 1 Januari 2023'),
        isTrue,
      );
      expect(
        ScheduleValidator.isDocumentExpired('menunggu_pelaksana', 'Minggu, 1 Januari 2023'),
        isFalse,
      );
      expect(
        ScheduleValidator.isDocumentExpired('disetujui', ScheduleValidator.formatUpcomingDateID(14)),
        isFalse,
      );
    });

    test('rejects fictitious calendar dates and mismatched Indonesian day names', () {
      final feb30 = ScheduleValidator.validateStrictCalendarDate('MINGGU, 30 FEBRUARI 2027');
      expect(feb30.ok, isFalse);
      expect(feb30.message, contains('tidak valid menurut kalender'));

      // 28 Februari 2027 adalah Minggu, bukan Senin
      final wrongDay = ScheduleValidator.validateStrictCalendarDate('Senin, 28 Februari 2027');
      expect(wrongDay.ok, isFalse);
      expect(wrongDay.message, contains('tidak valid menurut kalender'));

      final realDay = ScheduleValidator.validateStrictCalendarDate(
        ScheduleValidator.formatUpcomingDateID(14),
      );
      expect(realDay.ok, isTrue);
    });

    test('rejects invalid 24-hour times such as 26.00-28.00 and supports s.d. selesai', () {
      final invalidHour = ScheduleValidator.validateStrictTimeRange('26.00-28.00');
      expect(invalidHour.ok, isFalse);
      expect(invalidHour.field, 'eventTime');

      final validRange = ScheduleValidator.validateStrictTimeRange('08.00 - 15.00 WIB');
      expect(validRange.ok, isTrue);

      final validUntilDone = ScheduleValidator.validateStrictTimeRange('08.00 WIB - selesai');
      expect(validUntilDone.ok, isTrue);
    });

    test('validates 3-digit official regNumber and Roman month synchronization', () {
      final malformed = ScheduleValidator.validateOfficialRegNumber(
        '03090932/G/KS/HIMATIF/UNTIDAR/IX/2026',
        letterDate: '10 Desember 2026',
      );
      expect(malformed.ok, isFalse);

      final wrongRoman = ScheduleValidator.validateOfficialRegNumber(
        '031.a/E/PM/HIMATIF/UNTIDAR/IX/2026',
        letterDate: '10 Desember 2026',
      );
      expect(wrongRoman.ok, isFalse);
      expect(wrongRoman.message, contains('/XII/2026'));

      final validReg = ScheduleValidator.validateOfficialRegNumber(
        '031.a/E/PM/HIMATIF/UNTIDAR/XII/2026',
        letterDate: '10 Desember 2026',
      );
      expect(validReg.ok, isTrue);
    });

    test('blocks informal or nonsensical text fields (SAYA, MAKAN, AYO BRO, WARJO, MM)', () {
      final badFields = ScheduleValidator.validateFormalLetterFields(
        title: 'MAKAN',
        eventName: 'AYO BRO',
        destination: 'SAYA',
        location: 'WARJO',
        borrowedItems: 'MM',
      );
      expect(badFields.ok, isFalse);

      final goodFields = ScheduleValidator.validateFormalLetterFields(
        title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
        eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
        destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
        location: 'Gedung FT 03 Ruang Kelas E.03.3.04',
        borrowedItems: '2 ruang kelas, 1 proyektor, dan perangkat audio',
        contactName: 'Ilyasa',
      );
      expect(goodFields.ok, isTrue);

      final emojiDest = ScheduleValidator.validateFormalLetterFields(
        title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
        eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
        destination: 'Yth. Rektor 🤭🤭🤭 di Universitas Tidar',
        location: 'Gedung FT 03 Ruang Kelas E.03.3.04',
        borrowedItems: '2 ruang kelas, 1 proyektor, dan perangkat audio',
      );
      expect(emojiDest.ok, isFalse);
      expect(emojiDest.field, 'destination');

      final emojiTitle = ScheduleValidator.validateFormalLetterFields(
        title: 'Surat Permohonan Peminjaman Gedung 🔥',
        eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
        destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
        location: 'Gedung FT 03 Ruang Kelas E.03.3.04',
        borrowedItems: '2 ruang kelas, 1 proyektor, dan perangkat audio',
      );
      expect(emojiTitle.ok, isFalse);
      expect(emojiTitle.field, 'title');
    });
  });
}
