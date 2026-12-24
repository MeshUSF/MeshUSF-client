/// The time to show for a channel message whose own time is wrong.
class CorrectedTime {
  final DateTime time;

  /// True when the real sending time cannot be known: the message waited in
  /// the radio, and [time] is only when this app collected it.
  final bool isArrival;

  const CorrectedTime(this.time, {required this.isArrival});
}

/// Finds channel messages stamped by a radio whose clock is wrong.
///
/// A mesh message carries its sender's clock, and most radios have no clock
/// battery: one that was switched off for a day runs a day behind until a
/// phone or GPS sets it. Sorted by that stamp, a brand-new message is filed
/// under yesterday, where nobody sees it.
///
/// A message cannot come from the future, and cannot be older than the last
/// moment the radio had nothing waiting for the app. A stamp outside that
/// window is wrong.
class MessageClock {
  static const tolerance = Duration(minutes: 2);

  DateTime? _queueEmptyAt;
  bool _nothingWaiting = false;
  ({DateTime radio, DateTime real, DateTime? switchedOn})? _clockSet;

  /// A radio connected. [queueEmptyAt] is when this app last emptied its
  /// queue, or null when it never did. [sameRadio]: it is the one from before,
  /// so messages from before a dropped connection may still be waiting.
  void onConnected({DateTime? queueEmptyAt, bool sameRadio = false}) {
    _queueEmptyAt = queueEmptyAt;
    _nothingWaiting = false;
    if (!sameRadio) _clockSet = null;
  }

  /// The radio told its [radio] time, just before the app sets its clock.
  /// Everything the radio sent until then is off by the same amount, back to
  /// when it was switched on, [upFor] ago (null when it did not say). Its
  /// clock stands still while it is off, so for a message it kept from before
  /// that, this tells nothing.
  void onRadioTime(DateTime radio, {required DateTime now, Duration? upFor}) {
    if (radio.difference(now).abs() > tolerance) {
      _clockSet = (
        radio: radio,
        real: now,
        switchedOn: upFor == null ? null : radio.subtract(upFor),
      );
    }
  }

  /// The radio has no more messages for the app.
  void onQueueEmpty({required DateTime now}) {
    _queueEmptyAt = now;
    _nothingWaiting = true;
    _clockSet = null;
  }

  /// The radio announced a new message. If nothing was waiting before it, it
  /// arrived just now.
  void onMessageWaiting({required DateTime now}) {
    if (_nothingWaiting) _queueEmptyAt = now;
    _nothingWaiting = false;
  }

  /// Checks a message stamped [stamp]. Returns null when that is believable.
  ///
  /// [isLive]: the radio heard it just now, so it did not wait in the queue.
  /// [sentByRadio]: the connected radio sent it itself.
  CorrectedTime? check(
    DateTime stamp, {
    required DateTime now,
    bool isLive = false,
    bool sentByRadio = false,
  }) {
    final queueEmptyAt = _queueEmptyAt;
    final earliest = isLive
        ? now
        : queueEmptyAt == null || queueEmptyAt.isAfter(now)
        ? null
        : queueEmptyAt;

    final clockSet = _clockSet;
    final switchedOn = clockSet?.switchedOn;
    final keptWhileOff = switchedOn != null && stamp.isBefore(switchedOn);
    if (sentByRadio && clockSet != null && !keptWhileOff) {
      if (_fits(stamp, from: clockSet.real, now: now)) return null;
      final sentAt = stamp.add(clockSet.real.difference(clockSet.radio));
      if (_fits(sentAt, from: earliest, now: now)) {
        return CorrectedTime(
          sentAt.isAfter(now) ? now : sentAt,
          isArrival: false,
        );
      }
    } else if (_fits(stamp, from: earliest, now: now)) {
      return null;
    }

    return CorrectedTime(
      now,
      isArrival: earliest == null || now.difference(earliest) > tolerance,
    );
  }

  static bool _fits(DateTime time, {DateTime? from, required DateTime now}) =>
      !time.isAfter(now.add(tolerance)) &&
      (from == null || !time.isBefore(from.subtract(tolerance)));
}
