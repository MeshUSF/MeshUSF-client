import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/helpers/channel_sender.dart';

void main() {
  (String, String) split(String text, [Set<String> known = const {}]) {
    final (:senderName, text: message) = ChannelSender.split(
      text,
      isKnownName: known.contains,
    );
    return (senderName, message);
  }

  group('split', () {
    test('takes the name off the front', () {
      expect(split('Bo: on my way'), ('Bo', 'on my way'));
      expect(split('Bo: ETA 10:30: be ready'), ('Bo', 'ETA 10:30: be ready'));
      expect(split('Bo: '), ('Bo', ''));
      expect(ChannelSender.split('Bo: hi').senderName, 'Bo');
    });

    test('accepts brackets and colons in the name', () {
      expect(split('[CERT] Bo: on my way'), ('[CERT] Bo', 'on my way'));
      expect(split('Bo [A]: see [1]: ok'), ('Bo [A]', 'see [1]: ok'));
      expect(split('KJ4:Bo: on my way'), ('KJ4:Bo', 'on my way'));
    });

    test('needs to know a name that has ": " in it', () {
      const text = 'Team: Red: on my way';
      expect(split(text), ('Team', 'Red: on my way'));
      expect(split(text, {'Team: Red'}), ('Team: Red', 'on my way'));
      expect(split(text, {'Team', 'Team: Red'}), ('Team: Red', 'on my way'));
      expect(split(text, {'Red'}), ('Team', 'Red: on my way'));
    });

    test('accepts a missing space, as before', () {
      expect(split('Bo:on my way'), ('Bo', 'on my way'));
      expect(split('[bot]:on my way'), ('Unknown', '[bot]:on my way'));
    });

    test('keeps the whole text when there is no name', () {
      for (final text in [
        '',
        ':',
        'Bo:',
        ': hello',
        'hello',
        '${'x' * 50}: y',
      ]) {
        expect(split(text), ('Unknown', text));
      }
      final longest = 'x' * 49;
      expect(split('$longest: y'), (longest, 'y'));
    });
  });

  group('splitReply', () {
    (String, String)? splitReply(String text) {
      final reply = ChannelSender.splitReply(text);
      return reply == null ? null : (reply.senderName, reply.text);
    }

    test('finds the name and the message', () {
      expect(splitReply('@[Bo] on my way'), ('Bo', 'on my way'));
      expect(splitReply('@[Bo]\n on\nmy way'), ('Bo', 'on\nmy way'));
      expect(splitReply('@[Bo] see [1] and [2] ok'), (
        'Bo',
        'see [1] and [2] ok',
      ));
    });

    test('accepts brackets in the name', () {
      expect(splitReply('@[[CERT] Bo] on my way'), ('[CERT] Bo', 'on my way'));
      expect(splitReply('@[Bo [A]] see [1] ok'), ('Bo [A]', 'see [1] ok'));
      expect(splitReply('@[Bo :]] on my way'), ('Bo :]', 'on my way'));
      expect(splitReply('@[Bo :[] on my way'), ('Bo :[', 'on my way'));
    });

    test('leaves other text alone', () {
      for (final text in [
        '',
        'hello',
        '@[Bo]',
        '@[Bo] ',
        '@[] hello',
        '@Bo hello',
        'see @[Bo] there',
        '@[${'x' * 50}] hello',
      ]) {
        expect(splitReply(text), isNull, reason: '"$text"');
      }
    });
  });

  test('isClearName refuses what other apps look for', () {
    for (final name in ['Bo', 'CERT Bo-2', 'José (A)', '🚑 Bo']) {
      expect(ChannelSender.isClearName(name), isTrue, reason: name);
    }
    for (final name in ['[CERT] Bo', 'Bo]', 'Team:Red']) {
      expect(ChannelSender.isClearName(name), isFalse, reason: name);
    }
  });
}
