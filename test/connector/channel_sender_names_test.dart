import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/connector/meshcore_connector.dart';
import 'package:meshusf/connector/meshcore_protocol.dart';
import 'package:meshusf/models/channel.dart';
import 'package:meshusf/models/channel_message.dart';
import 'package:meshusf/storage/prefs_manager.dart';
import 'package:pointycastle/export.dart' hide Digest;
import 'package:shared_preferences/shared_preferences.dart';

final _psk = Uint8List.fromList(List.generate(16, (i) => i * 7 + 3));
final _channel = Channel(index: 1, name: 'USF CERT', psk: _psk);

class _Connector extends MeshCoreConnector {
  @override
  bool get isConnected => true;

  @override
  Future<void> sendFrame(
    Uint8List data, {
    String? channelSendQueueId,
    bool expectsGenericAck = false,
    bool waitForGenericAck = false,
  }) async {}

  /// Feeds [frame] in as if the radio had just sent it.
  Future<void> receive(List<int> frame) async {
    handleFrameForTest(frame);
    await pumpEventQueue();
  }

  List<ChannelMessage> get messages => getChannelMessages(_channel);
}

List<int> _uint32(int v) => [for (var i = 0; i < 4; i++) v >> 8 * i & 0xFF];
int _secs(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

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

List<int> _contact(int code, String name) => [
  code,
  ...List.generate(32, (i) => i + 100),
  ...[advTypeChat, 0, 0xFF],
  ...List.filled(64, 0),
  ...utf8.encode(name),
  ...List.filled(32 - name.length, 0),
  ..._uint32(1700000000),
  ...List.filled(12, 0),
];

Future<_Connector> _connect({required String selfName}) async {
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
    ...utf8.encode(selfName),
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

  test('a name with brackets shows, however the message gets here', () async {
    final connector = await _connect(selfName: 'Sam');
    final now = DateTime.now();
    await connector.receive(_queued(now, '[CERT] Bo: Need water'));
    await connector.receive(_heard(now, '[CERT] Al: On my way'));
    expect(connector.messages.map((m) => (m.senderName, m.text)), [
      ('[CERT] Bo', 'Need water'),
      ('[CERT] Al', 'On my way'),
    ]);
  });

  test('a reply to a name with brackets finds its message', () async {
    final connector = await _connect(selfName: 'Sam');
    final now = DateTime.now();
    await connector.receive(_queued(now, '[CERT] Bo: Need water'));
    await connector.receive(_queued(now, 'Al: @[[CERT] Bo] On my way'));
    final [original, reply] = connector.messages;
    expect(reply.text, 'On my way');
    expect(reply.replyToMessageId, original.messageId);
    expect(reply.replyToSenderName, '[CERT] Bo');
  });

  test('a name with ": " in it shows once the radio knows it', () async {
    final connector = await _connect(selfName: 'Sam');
    final now = DateTime.now();
    await connector.receive(_heard(now, 'Team: Red: Need water'));
    expect(connector.messages.single.senderName, 'Team');

    await connector.receive(_contact(pushCodeNewAdvert, 'Team: Red'));
    await connector.receive(_heard(now, 'Team: Red: Need food'));
    expect(connector.messages.last.senderName, 'Team: Red');
    expect(connector.messages.last.text, 'Need food');

    await connector.receive(_contact(respCodeContact, 'Team: Blue'));
    await connector.receive(_queued(now, 'Team: Blue: Got both'));
    expect(connector.messages.last.senderName, 'Team: Blue');
  });

  for (final selfName in ['[CERT] Sam', 'CERT: Sam']) {
    test('a repeat of a message from you, $selfName, is not new', () async {
      final connector = await _connect(selfName: selfName);
      await connector.sendChannelMessage(_channel, 'Need water');
      final sentAt = connector.messages.single.timestamp;
      await connector.receive(_heard(sentAt, '$selfName: Need water'));

      expect(connector.messages.single.isOutgoing, isTrue);
      expect(connector.messages.single.repeatCount, 1);
    });
  }
}
