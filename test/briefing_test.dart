import 'package:alpha_mail/mail/briefing.dart';
import 'package:alpha_mail/screens/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('briefingDue', () {
    final on = const AppSettings(briefing: true);
    expect(
      briefingDue(const AppSettings(), null, DateTime(2026, 12, 25, 9)),
      false,
    );
    expect(briefingDue(on, null, DateTime(2026, 12, 25, 7, 59)), false);
    expect(briefingDue(on, null, DateTime(2026, 12, 25, 8)), true);
    final today = AppSettings.dayKey(DateTime(2026, 12, 25));
    expect(briefingDue(on, today, DateTime(2026, 12, 25, 9)), false);
    expect(briefingDue(on, today, DateTime(2026, 12, 26, 9)), true);
  });

  test('briefingText', () {
    expect(briefingText(0, 0), isNull);
    expect(briefingText(5, 2), '안 읽은 메일 5통, 중요한 것 2통 · 눌러서 들어 보세요');
    expect(briefingText(3, 0), '안 읽은 메일 3통 · 눌러서 들어 보세요');
  });

  test('settings json round trip; an old briefedOn key is ignored', () {
    final s = const AppSettings(briefing: true, briefingMinutes: 500);
    final r = AppSettings.fromJson(s.toJson());
    expect([r.briefing, r.briefingMinutes], [true, 500]);
    expect(s.toJson().containsKey('briefedOn'), false);
    final old = AppSettings.fromJson({'listSize': 10, 'briefedOn': '2026-1-1'});
    expect([old.briefing, old.briefingMinutes], [false, 480]);
  });

  group('runBriefing', () {
    final at = DateTime(2026, 12, 25, 9);
    final today = AppSettings.dayKey(at);
    const on = AppSettings(briefing: true);

    Future<(List<String>, List<String>, bool)> run(
      String? mark,
      Future<({int unread, int important})> Function() count,
    ) async {
      final told = <String>[];
      final saved = <String>[];
      final done = await runBriefing(
        now: at,
        load: () async => on,
        readMark: () async => mark,
        count: count,
        notify: (t) async => told.add(t),
        writeMark: (d) async => saved.add(d),
      );
      return (told, saved, done);
    }

    test('tells once and marks the day', () async {
      final (told, saved, done) = await run(
        null,
        () async => (unread: 3, important: 1),
      );
      expect(told, ['안 읽은 메일 3통, 중요한 것 1통 · 눌러서 들어 보세요']);
      expect(saved, [today]);
      expect(done, true);
    });

    test('no unread: marks the day, says nothing', () async {
      final (told, saved, _) = await run(
        null,
        () async => (unread: 0, important: 0),
      );
      expect(told, isEmpty);
      expect(saved, [today]);
    });

    test('not due: nothing counted, nothing saved', () async {
      final (told, saved, _) = await run(
        today,
        () async => throw StateError('must not count'),
      );
      expect([told, saved], [isEmpty, isEmpty]);
    });

    test('failure: no notice, day not marked, retried next hour', () async {
      final (told, saved, done) = await run(
        null,
        () async => throw StateError('network'),
      );
      expect([told, saved], [isEmpty, isEmpty]);
      expect(done, true);
    });
  });

  group('아침 브리핑 switch', () {
    Future<List<bool>> tap(WidgetTester tester, {required bool allowed}) async {
      final scheduled = <bool>[];
      var shown = const AppSettings();
      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsScreen(
            from: const ['설정'],
            settings: shown,
            onChanged: (s) => shown = s,
            askPermission: () async => allowed,
            schedule: (on) async => scheduled.add(on),
          ),
        ),
      );
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      scheduled.add(shown.briefing);
      return scheduled;
    }

    testWidgets('allowed: on and scheduled', (tester) async {
      expect(await tap(tester, allowed: true), [true, true]);
    });

    testWidgets('refused: stays off, nothing scheduled', (tester) async {
      expect(await tap(tester, allowed: false), [false]);
      expect(tester.widget<Switch>(find.byType(Switch)).value, false);
    });
  });
}
