import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/connector/message_clock.dart';

void main() {
  final now = DateTime(2026, 12, 22, 14, 30);
  DateTime ago({int days = 0, int hours = 0, int minutes = 0}) =>
      now.subtract(Duration(days: days, hours: hours, minutes: minutes));

  test('a believable stamp is left alone', () {
    final clock = MessageClock()..onConnected(queueEmptyAt: ago(hours: 5));
    expect(clock.check(now, now: now), isNull);
    expect(clock.check(ago(hours: 3), now: now), isNull);
    expect(clock.check(ago(minutes: 1), now: now, isLive: true), isNull);
    expect(clock.check(now.add(const Duration(minutes: 1)), now: now), isNull);
  });

  test('a message heard live cannot be old', () {
    final clock = MessageClock()..onConnected(queueEmptyAt: ago(days: 9));
    final fixed = clock.check(ago(days: 5), now: now, isLive: true)!;
    expect(fixed.time, now);
    expect(fixed.isArrival, isFalse);
  });

  test('a message cannot come from the future', () {
    final clock = MessageClock()..onConnected(queueEmptyAt: ago(hours: 5));
    final future = now.add(const Duration(days: 400));
    expect(clock.check(future, now: now)!.time, now);
    expect(clock.check(future, now: now, isLive: true)!.time, now);
  });

  test('a waiting message cannot be older than the last empty queue', () {
    final clock = MessageClock()..onConnected(queueEmptyAt: ago(hours: 5));
    final fixed = clock.check(ago(days: 1), now: now)!;
    expect(fixed.time, now);
    expect(fixed.isArrival, isTrue, reason: 'it was sent some time today');
  });

  test('without a last empty queue any past stamp is accepted', () {
    final clock = MessageClock()..onConnected();
    expect(clock.check(ago(days: 300), now: now), isNull);
  });

  test('a last empty queue in the future (phone clock fixed) is ignored', () {
    final clock = MessageClock()
      ..onConnected(queueEmptyAt: now.add(const Duration(days: 2)));
    expect(clock.check(ago(days: 3), now: now), isNull);
  });

  test('a message announced after an empty queue arrived just now', () {
    final clock = MessageClock()
      ..onConnected()
      ..onQueueEmpty(now: ago(hours: 5))
      ..onMessageWaiting(now: now);
    final fixed = clock.check(ago(hours: 3), now: now)!;
    expect(fixed.time, now);
    expect(fixed.isArrival, isFalse);
  });

  test('a second announcement does not hide how long the first waited', () {
    final clock = MessageClock()
      ..onConnected()
      ..onQueueEmpty(now: ago(hours: 5))
      ..onMessageWaiting(now: ago(hours: 1))
      ..onMessageWaiting(now: now);
    expect(clock.check(ago(minutes: 50), now: now), isNull);
  });

  group('messages the radio sent before the app set its clock', () {
    // Switched on after 3 days in a drawer; the phone connects at 14:30.
    MessageClock threeDaysBehind() => MessageClock()
      ..onConnected(queueEmptyAt: ago(days: 4))
      ..onRadioTime(ago(days: 3), now: now);

    test('get their real time back', () {
      final fixed = threeDaysBehind().check(
        ago(days: 3, minutes: 20),
        now: now,
        sentByRadio: true,
      )!;
      expect(fixed.time, ago(minutes: 20));
      expect(fixed.isArrival, isFalse);
    });

    test('later ones already carry the right time', () {
      final later = now.add(const Duration(seconds: 40));
      expect(
        threeDaysBehind().check(later, now: later, sentByRadio: true),
        isNull,
      );
    });

    test('messages from other radios are not shifted', () {
      expect(threeDaysBehind().check(ago(minutes: 20), now: now), isNull);
    });

    test('a clock that runs ahead is taken back', () {
      final clock = MessageClock()
        ..onConnected(queueEmptyAt: ago(hours: 5))
        ..onRadioTime(now.add(const Duration(days: 30)), now: now);
      final fixed = clock.check(
        now.add(const Duration(days: 29, hours: 23)),
        now: now,
        sentByRadio: true,
      )!;
      expect(fixed.time, ago(hours: 1));
      expect(fixed.isArrival, isFalse);
    });

    test('the correction outlives a dropped connection', () {
      final clock = threeDaysBehind()
        ..onConnected(queueEmptyAt: ago(days: 4), sameRadio: true)
        ..onRadioTime(now, now: now);
      final fixed = clock.check(
        ago(days: 3, minutes: 5),
        now: now,
        sentByRadio: true,
      );
      expect(fixed!.time, ago(minutes: 5));
    });

    test('but not an emptied queue or another radio', () {
      final stamp = ago(days: 3, minutes: 5);
      final emptied = threeDaysBehind()..onQueueEmpty(now: now);
      expect(emptied.check(stamp, now: now, sentByRadio: true)!.time, now);
      final other = threeDaysBehind()..onConnected();
      expect(other.check(stamp, now: now, sentByRadio: true), isNull);
    });
  });

  group('messages the radio kept while it was switched off', () {
    // It had the right time until 3 days ago, and was then switched off with
    // messages waiting. On again 10 minutes ago, its clock goes on from there.
    MessageClock offForThreeDays({
      DateTime? queueEmptyAt,
      Duration? upFor = const Duration(minutes: 10),
    }) => MessageClock()
      ..onConnected(queueEmptyAt: queueEmptyAt ?? ago(days: 4))
      ..onRadioTime(ago(days: 3), now: now, upFor: upFor);

    CorrectedTime? sent(MessageClock clock, DateTime stamp) =>
        clock.check(stamp, now: now, sentByRadio: true);

    test('keep their own time', () {
      expect(sent(offForThreeDays(), ago(days: 3, minutes: 12)), isNull);
      expect(sent(offForThreeDays(), ago(days: 3, hours: 5)), isNull);
    });

    test('only those: later ones are still shifted', () {
      final fixed = sent(offForThreeDays(), ago(days: 3, minutes: 9))!;
      expect(fixed.time, ago(minutes: 9));
      expect(fixed.isArrival, isFalse);
    });

    test('only tell when they were got if their own time is wrong too', () {
      final clock = offForThreeDays(queueEmptyAt: ago(days: 1));
      final fixed = sent(clock, ago(days: 3, minutes: 12))!;
      expect(fixed.time, now);
      expect(fixed.isArrival, isTrue);
    });

    test('are shifted by a radio that cannot say how long it is on', () {
      final fixed = sent(
        offForThreeDays(upFor: null),
        ago(days: 3, minutes: 12),
      )!;
      expect(fixed.time, ago(minutes: 12));
    });
  });
}
