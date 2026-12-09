import 'package:flutter_test/flutter_test.dart';
import 'package:livebridge/state/time_format.dart';

void main() {
  group('formatDate', () {
    test('zero-pads single-digit months and days', () {
      expect(formatDate(DateTime(2026, 3, 7)), '2026-03-07');
    });

    test('keeps two-digit months and days', () {
      expect(formatDate(DateTime(2026, 12, 31)), '2026-12-31');
    });

    test('pads a year below 1000 to four digits', () {
      expect(formatDate(DateTime(999, 1, 2)), '0999-01-02');
      expect(formatDate(DateTime(42, 5, 6)), '0042-05-06');
    });
  });

  group('formatHourMinute', () {
    test('shows midnight as 00:00', () {
      expect(formatHourMinute(DateTime(2026, 12, 9)), '00:00');
    });

    test('zero-pads single-digit hours and minutes', () {
      expect(formatHourMinute(DateTime(2026, 12, 9, 5, 4)), '05:04');
    });

    test('keeps two-digit hours and minutes', () {
      expect(formatHourMinute(DateTime(2026, 12, 9, 23, 59)), '23:59');
    });
  });

  group('formatTime', () {
    test('shows midnight as 00:00:00', () {
      expect(formatTime(DateTime(2026, 12, 9)), '00:00:00');
    });

    test('zero-pads single-digit hours, minutes and seconds', () {
      expect(formatTime(DateTime(2026, 12, 9, 1, 2, 3)), '01:02:03');
    });
  });

  group('formatDateTime', () {
    test('joins the padded date and hour:minute with a space', () {
      expect(formatDateTime(DateTime(2026, 3, 7, 5, 4, 59)), '2026-03-07 05:04');
    });

    test('shows midnight on a year below 1000', () {
      expect(formatDateTime(DateTime(999, 1, 1)), '0999-01-01 00:00');
    });
  });
}
