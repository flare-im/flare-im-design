import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final morning = DateTime(2026, 9, 14, 9, 5);
  final evening = DateTime(2026, 9, 14, 21, 40);
  final midnight = DateTime(2026, 9, 14, 0, 7);
  final noon = DateTime(2026, 9, 14, 12, 30);

  group('fullDateTime', () {
    test(
      'record timestamps skip missing, sentinel or unrepresentable dates',
      () {
        String? format(int? ms) =>
            FlareTimeFormat.fullDateTimeFromMs(ms, locale: 'en-US');
        expect(format(evening.millisecondsSinceEpoch), '9/14/2026 9:40 PM');
        expect(format(null), isNull);
        expect(format(0), isNull);
        expect(format(-1), isNull);
        expect(format(9223372036854775807), isNull);
      },
    );

    test(
      'records retain their date and follow the explicit application locale',
      () {
        expect(
          FlareTimeFormat.fullDateTime(evening, locale: 'zh-CN'),
          '2026/9/14 21:40',
        );
        expect(
          FlareTimeFormat.fullDateTime(evening, locale: 'en-US'),
          '9/14/2026 9:40 PM',
        );
        expect(
          FlareTimeFormat.fullDateTime(evening, locale: 'en-GB'),
          '14/9/2026 21:40',
        );
      },
    );
  });

  group('messageTime', () {
    test('24-hour locales use a two-digit hour', () {
      for (final locale in ['zh-CN', 'zh_Hans_CN', 'ja-JP', 'de-DE', 'en-GB']) {
        expect(
          FlareTimeFormat.messageTime(morning, locale: locale),
          '09:05',
          reason: locale,
        );
        expect(FlareTimeFormat.messageTime(evening, locale: locale), '21:40');
      }
    });

    test('12-hour locales mark the half of the day', () {
      expect(FlareTimeFormat.messageTime(morning, locale: 'en-US'), '9:05 AM');
      expect(FlareTimeFormat.messageTime(evening, locale: 'en_US'), '9:40 PM');
      expect(FlareTimeFormat.messageTime(midnight, locale: 'en'), '12:07 AM');
      expect(FlareTimeFormat.messageTime(noon, locale: 'en-AU'), '12:30 PM');
      expect(FlareTimeFormat.messageTime(evening, locale: 'ko-KR'), '오후 9:40');
      expect(FlareTimeFormat.messageTime(morning, locale: 'zh-TW'), '上午9:05');
      expect(
        FlareTimeFormat.messageTime(evening, locale: 'zh-Hant-HK'),
        '下午9:40',
      );
    });

    test('an unlisted locale reads a 24-hour clock', () {
      expect(FlareTimeFormat.messageTime(evening, locale: 'xx'), '21:40');
      expect(FlareTimeFormat.messageTime(evening, locale: ''), '21:40');
    });
  });

  group('conversationTime', () {
    final now = DateTime(2026, 9, 14, 18);
    String label(DateTime time, String locale, {DateTime? at}) =>
        FlareTimeFormat.conversationTime(
          time,
          yesterday: 'Yesterday',
          locale: locale,
          now: at ?? now,
        );

    test('the same calendar day shows the clock', () {
      expect(label(morning, 'zh-CN'), '09:05');
      expect(label(morning, 'en-US'), '9:05 AM');
    });

    test('the previous calendar day is yesterday, across months', () {
      expect(label(DateTime(2026, 9, 13, 23, 59), 'zh-CN'), 'Yesterday');
      expect(
        label(
          DateTime(2026, 8, 31, 8),
          'en-US',
          at: DateTime(2026, 9, 1, 0, 1),
        ),
        'Yesterday',
      );
      expect(
        label(DateTime(2025, 12, 31, 22), 'de-DE', at: DateTime(2026, 1, 1, 9)),
        'Yesterday',
      );
    });

    test('earlier this year is month and day in the locale order', () {
      final day = DateTime(2026, 3, 7, 10);
      expect(label(day, 'zh-CN'), '3/7');
      expect(label(day, 'ja-JP'), '3/7');
      expect(label(day, 'en-US'), '3/7');
      expect(label(day, 'en-GB'), '7/3');
      expect(label(day, 'fr-FR'), '7/3');
      expect(label(day, 'de-DE'), '7.3');
      expect(label(day, 'nl-NL'), '7-3');
      expect(label(day, 'ko-KR'), '3. 7.');
    });

    test('an earlier year adds the year', () {
      final day = DateTime(2024, 11, 2, 10);
      expect(label(day, 'zh-CN'), '2024/11/2');
      expect(label(day, 'en-US'), '11/2/2024');
      expect(label(day, 'en-GB'), '2/11/2024');
      expect(label(day, 'de-DE'), '2.11.2024');
      expect(label(day, 'ko-KR'), '2024. 11. 2.');
    });

    test('two days ago is a date, not yesterday', () {
      expect(label(DateTime(2026, 9, 12, 20), 'zh-CN'), '9/12');
    });
  });

  group('relativeTime', () {
    final now = DateTime(2026, 9, 14, 12);
    String label(DateTime time, {DateTime? at}) => FlareTimeFormat.relativeTime(
      time,
      justNow: 'now',
      minutesAgo: (n) => '${n}m',
      hoursAgo: (n) => '${n}h',
      daysAgo: (n) => '${n}d',
      yesterday: 'Yesterday',
      locale: 'zh-CN',
      now: at ?? now,
    );

    test('counts down from a minute to a week, then the day label', () {
      expect(label(now.subtract(const Duration(seconds: 59))), 'now');
      expect(label(now.subtract(const Duration(minutes: 5))), '5m');
      expect(label(now.subtract(const Duration(hours: 3))), '3h');
      expect(label(now.subtract(const Duration(days: 6))), '6d');
      expect(label(DateTime(2026, 9, 1, 8)), '9/1');
    });

    test('a time ahead of now is just now', () {
      expect(label(now.add(const Duration(minutes: 2))), 'now');
    });

    test('counts from the server clock unless now is given', () {
      // Whole milliseconds, like a server instant: the server clock reads
      // milliseconds, so a microsecond-precise now came out 9m 59.999s ago.
      final device = DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch,
      );
      FlareServerClock.setOffsetMs(10 * 60 * 1000);
      addTearDown(() => FlareServerClock.setOffsetMs(null));
      expect(
        FlareTimeFormat.relativeTime(
          device,
          justNow: 'now',
          minutesAgo: (n) => '${n}m',
          hoursAgo: (n) => '${n}h',
          daysAgo: (n) => '${n}d',
          yesterday: 'Yesterday',
          locale: 'zh-CN',
        ),
        '10m',
      );
    });
  });
}
