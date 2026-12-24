import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshusf/connector/meshcore_protocol.dart';
import 'package:meshusf/models/channel_message.dart';

void main() {
  group('ChannelMessage.fromFrame sent-by-radio flag', () {
    Uint8List frame({required bool v3, required int reserved}) {
      final writer = BytesBuilder();
      if (v3) {
        writer.add([respCodeChannelMsgRecvV3, 0x00, 0x00, reserved]);
      } else {
        writer.addByte(respCodeChannelMsgRecv);
      }
      writer.addByte(0); // channel index
      writer.addByte(0); // path_len: sent by this radio
      writer.addByte(txtTypePlain);
      writer.add([0x01, 0x00, 0x00, 0x00]);
      writer.add(utf8.encode('Radio1: Help needed'));
      writer.addByte(0);
      return writer.toBytes();
    }

    test('V3 frame with the flag is outgoing', () {
      final message = ChannelMessage.fromFrame(
        frame(v3: true, reserved: channelMsgFlagSentByRadio),
      )!;
      expect(message.isOutgoing, isTrue);
      expect(message.status, ChannelMessageStatus.sent);
      expect(message.senderName, 'Radio1');
      expect(message.text, 'Help needed');
      expect(message.channelIndex, 0);
    });

    test('V3 frame without the flag is incoming', () {
      final message = ChannelMessage.fromFrame(frame(v3: true, reserved: 0))!;
      expect(message.isOutgoing, isFalse);
    });

    test('other reserved bits do not mark it outgoing', () {
      final message = ChannelMessage.fromFrame(
        frame(v3: true, reserved: 0x7F),
      )!;
      expect(message.isOutgoing, isFalse);
    });

    test('V2 frame has no flag and is incoming', () {
      final message = ChannelMessage.fromFrame(frame(v3: false, reserved: 0))!;
      expect(message.isOutgoing, isFalse);
      expect(message.text, 'Help needed');
    });
  });
}
