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
  });
}
