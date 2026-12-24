import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/connector/meshcore_connector.dart';
import 'package:meshusf/connector/meshcore_protocol.dart';
import 'package:meshusf/models/channel.dart';
import 'package:meshusf/models/channel_message.dart';
import 'package:meshusf/storage/channel_message_store.dart';
import 'package:meshusf/storage/prefs_manager.dart';
import 'package:pointycastle/export.dart' hide Digest;
import 'package:shared_preferences/shared_preferences.dart';

final _psk = Uint8List.fromList(List.generate(16, (i) => i * 7 + 3));
final _channel = Channel(index: 1, name: 'USF CERT', psk: _psk);

class _Connector extends MeshCoreConnector {
  final sentCommands = <int>[];

  @override
  bool get isConnected => true;

  @override
  Future<void> sendFrame(
    Uint8List data, {
    String? channelSendQueueId,
    bool expectsGenericAck = false,
    bool waitForGenericAck = false,
  }) async => sentCommands.add(data.first);

  /// Feeds [frame] in as if the radio had just sent it.
  Future<void> receive(List<int> frame) async {
    handleFrameForTest(frame);
    await pumpEventQueue();
  }

  List<ChannelMessage> get messages => getChannelMessages(_channel);
  int get unread => channels.single.unreadCount;
}

List<int> _uint32(int v) => [for (var i = 0; i < 4; i++) v >> 8 * i & 0xFF];
int _secs(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

/// The radio's copy of a message it sent itself.
List<int> _sentByRadio(DateTime stamp, String text) => [
  ...[respCodeChannelMsgRecvV3, 0, 0, channelMsgFlagSentByRadio],
  ...[_channel.index, 0, txtTypePlain],
  ..._uint32(_secs(stamp)),
  ...utf8.encode(text),
];

/// A message from another radio, waiting in this radio's queue.
List<int> _queued(DateTime stamp, String text) => [
  ...[respCodeChannelMsgRecvV3, 40, 0, 0, _channel.index, 1, txtTypePlain],
  ..._uint32(_secs(stamp)),
  ...utf8.encode(text),
];

/// A packet the radio just heard from a repeater, one hop away.
List<int> _heard(DateTime stamp, String text) {
  final plain = [..._uint32(_secs(stamp)), txtTypePlain, ...utf8.encode(text)];
  while (plain.length % 16 != 0) {
    plain.add(0);
  }
  final aes = ECBBlockCipher(AESEngine())..init(true, KeyParameter(_psk));
  final input = Uint8List.fromList(plain);
  final encrypted = Uint8List(input.length);
  for (var i = 0; i < input.length; i += 16) {
    aes.processBlock(input, i, encrypted, i);
  }
  final macKey = Uint8List(32)..setRange(0, 16, _psk);
  final mac = crypto.Hmac(crypto.sha256, macKey).convert(encrypted).bytes;
  return [
    ...[pushCodeLogRxData, 40, 200],
    ...[0x15, 1, 0xAB], // Flooded group text, one hop, through repeater AB.
    crypto.sha256.convert(_psk).bytes.first,
    ...mac.take(2),
    ...encrypted,
  ];
}

Future<_Connector> _connect() async {
  final connector = _Connector();
  addTearDown(connector.dispose);
  await connector.refreshDeviceInfo();
  await connector.receive([
    ...[respCodeSelfInfo, 1, 22, 22],
    ...List.generate(32, (i) => i + 1),
    ..._uint32(0),
    ..._uint32(0),
    ...[0, 0, 0, 0],
    ..._uint32(910525000),
    ..._uint32(62500),
    ...[7, 5],
    ...utf8.encode('Sam'),
    0,
  ]);
  await connector.receive([
    ...[respCodeChannelInfo, _channel.index],
    ...utf8.encode(_channel.name),
    ...List.filled(32 - _channel.name.length, 0),
    ..._psk,
  ]);
  return connector;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrefsManager.reset();
    await PrefsManager.initialize();
  });

  DateTime ago({int days = 0, int minutes = 0}) =>
      DateTime.now().subtract(Duration(days: days, minutes: minutes));
  Matcher closeTo(DateTime expected) => predicate<DateTime>(
    (t) => t.difference(expected).abs() < const Duration(seconds: 5),
    'is within 5 s of $expected',
  );

  group('a message sent from the radio itself', () {
    test('shows once, as yours, however often it is repeated', () async {
      final connector = await _connect();
      final now = DateTime.now();
      await connector.receive(_sentByRadio(now, 'Sam: Help needed'));
      await connector.receive(_heard(now, 'Sam: Help needed'));
      await connector.receive(_heard(now, 'Sam: Help needed'));

      final message = connector.messages.single;
      expect(message.isOutgoing, isTrue);
      expect(message.text, 'Help needed');
      expect(message.repeatCount, 2);
      expect(connector.unread, 0);
    });

    test('takes over an echo that got here first', () async {
      final connector = await _connect();
      final now = DateTime.now();
      await connector.receive(_heard(now, 'Sam: Help needed'));
      await connector.receive(_queued(now, 'Bo: On my way'));
      expect(connector.unread, 2);
      await connector.receive(_sentByRadio(now, 'Sam: Help needed'));

      expect(connector.messages.map((m) => m.isOutgoing), [true, false]);
      expect(connector.messages.first.repeatCount, 1);
      expect(connector.unread, 1);
      await connector.receive(_heard(now, 'Sam: Help needed'));
      expect(connector.messages, hasLength(2));
      expect(connector.messages.first.repeatCount, 2);
    });

    test('does not lower an unread count that was already cleared', () async {
      final connector = await _connect();
      final now = DateTime.now();
      await connector.receive(_heard(now, 'Sam: Help needed'));
      connector.markChannelRead(_channel.index);
      await connector.receive(_queued(now, 'Bo: On my way'));
      await connector.receive(_sentByRadio(now, 'Sam: Help needed'));
      expect(connector.unread, 1);
    });

    test('is not doubled when the radio hands it over twice', () async {
      final connector = await _connect();
      final now = DateTime.now();
      await connector.receive(_sentByRadio(now, 'Sam: Help needed'));
      await connector.receive(_sentByRadio(now, 'Sam: Help needed'));
      expect(connector.messages.single.repeatCount, 0);
    });

    test('stays separate from the same code sent a second later', () async {
      final connector = await _connect();
      final first = ago(minutes: 1);
      final second = first.add(const Duration(seconds: 1));
      await connector.receive(_sentByRadio(first, 'Sam: Help needed'));
      await connector.receive(_sentByRadio(second, 'Sam: Help needed'));
      await connector.receive(_heard(first, 'Sam: Help needed'));
      await connector.receive(_heard(second, 'Sam: Help needed'));
      await connector.receive(_heard(second, 'Sam: Help needed'));
      expect(connector.messages.map((m) => m.repeatCount), [1, 2]);
    });
  });

  group('a message from a radio whose clock is wrong', () {
    test('heard live is filed under now, and repeats still merge', () async {
      final connector = await _connect();
      final stamp = ago(days: 5);
      await connector.receive(_heard(stamp, 'Bo: Need water'));
      await connector.receive(_queued(stamp, 'Bo: Need water'));

      final message = connector.messages.single;
      expect(message.displayTime, closeTo(DateTime.now()));
      expect(message.isArrivalTime, isFalse);
      expect(_secs(message.timestamp), _secs(stamp));
      expect(message.repeatCount, 1);
    });

    test('that waited in the radio only tells when it was got', () async {
      final yesterday = await _connect();
      await yesterday.receive([respCodeNoMoreMessages]);
      const key = 'queue_empty_at_0102030405';
      expect(
        DateTime.fromMillisecondsSinceEpoch(PrefsManager.instance.getInt(key)!),
        closeTo(DateTime.now()),
      );
      await PrefsManager.instance.setInt(
        key,
        ago(days: 1).millisecondsSinceEpoch,
      );

      final today = await _connect(); // The app was closed and reopened.
      await today.receive(_queued(ago(days: 5), 'Bo: Need water'));
      await today.receive(_queued(ago(minutes: 90), 'Al: Here too'));
      final [wrong, right] = today.messages;
      expect(wrong.displayTime, closeTo(DateTime.now()));
      expect(wrong.isArrivalTime, isTrue);
      expect(right.correctedTime, isNull);
    });

    test('is asked for its time before its first message', () async {
      final connector = await _connect();
      connector.sentCommands.clear();
      await connector.receive([pushCodeMsgWaiting]);
      await connector.receive([respCodeNoMoreMessages]);
      await connector.receive([pushCodeMsgWaiting]);
      expect(connector.sentCommands, [
        ...[cmdGetStats, cmdGetDeviceTime, cmdSyncNextMessage],
        cmdSyncNextMessage,
      ]);
    });

    test('is this radio: its waiting messages get their real time', () async {
      final connector = await _connect();
      await connector.syncTime();
      expect(connector.sentCommands.reversed.take(3), [
        cmdSetDeviceTime,
        cmdGetDeviceTime,
        cmdGetStats,
      ], reason: 'the clock is read before it is set');

      // Three days in a drawer; a code 10 minutes ago; then the phone.
      await connector.receive([
        respCodeCurrTime,
        ..._uint32(_secs(ago(days: 3))),
      ]);
      await connector.receive(
        _sentByRadio(ago(days: 3, minutes: 10), 'Sam: Help needed'),
      );
      final message = connector.messages.single;
      expect(message.displayTime, closeTo(ago(minutes: 10)));
      expect(message.isArrivalTime, isFalse);
    });

    test('is this radio: one kept while it was off is not moved', () async {
      final connector = await _connect();
      // Sent 3 days ago, just before it was switched off. On for a minute.
      await connector.receive([
        ...[respCodeStats, statsTypeCore, 0xA0, 0x0F],
        ...[..._uint32(60), 0, 0, 0],
      ]);
      await connector.receive([
        respCodeCurrTime,
        ..._uint32(_secs(ago(days: 3))),
      ]);
      final before = ago(days: 3, minutes: 5);
      await connector.receive(_sentByRadio(before, 'Sam: Help needed'));
      await connector.receive(
        _sentByRadio(
          ago(days: 3).subtract(const Duration(seconds: 40)),
          'Sam: Checking in',
        ),
      );
      final [kept, recent] = connector.messages;
      expect(kept.text, 'Help needed');
      expect(kept.displayTime, closeTo(before));
      expect(kept.isArrivalTime, isFalse);
      expect(
        recent.displayTime,
        closeTo(DateTime.now().subtract(const Duration(seconds: 40))),
      );
    });

    test('keeps the corrected time after a restart of the app', () async {
      final store = ChannelMessageStore()..setPublicKeyHex = '0' * 64;
      final sent = ChannelMessage(
        senderName: 'Bo',
        text: 'Need water',
        timestamp: DateTime(2026, 12, 1, 9),
        isOutgoing: false,
        channelIndex: 1,
      );
      await store.saveChannelMessages(1, [
        sent,
        sent.copyWith(
          correctedTime: DateTime(2026, 12, 22, 14, 30),
          isArrivalTime: true,
        ),
      ]);
      final [plain, corrected] = await store.loadChannelMessages(1);
      expect(plain.displayTime, sent.timestamp);
      expect(plain.isArrivalTime, isFalse);
      expect(corrected.timestamp, sent.timestamp);
      expect(corrected.displayTime, DateTime(2026, 12, 22, 14, 30));
      expect(corrected.isArrivalTime, isTrue);
    });
  });

  test('a message with a right clock keeps its own time', () async {
    final connector = await _connect();
    await connector.receive([respCodeNoMoreMessages]);
    await connector.receive([pushCodeMsgWaiting]);
    await connector.receive(_queued(DateTime.now(), 'Bo: On my way'));
    expect(connector.messages.single.correctedTime, isNull);
  });
}
