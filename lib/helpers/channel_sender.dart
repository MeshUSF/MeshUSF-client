/// The sender's name in the text of a channel message.
///
/// Channel messages have no field for it. MeshCore puts the name in front of
/// the text instead: `<name>: <message>`.
class ChannelSender {
  static const String unknown = 'Unknown';
  static const int _maxNameLength = 49;

  static final RegExp _separators = RegExp(r'[:\[\]]');

  /// False for a name that other apps may not be able to tell from the text
  /// around it, in `<name>: <message>` or in a reply, `@[<name>] <message>`.
  static bool isClearName(String name) => !name.contains(_separators);

  /// Splits `<name>: <message>`. The first ": " ends the name, unless the name
  /// has one in it as well. Only somebody who knows the sender can tell, so
  /// [isKnownName] is asked about every longer name it could be.
  static ({String senderName, String text}) split(
    String text, {
    bool Function(String name)? isKnownName,
  }) {
    var end = 0;
    for (
      var i = text.indexOf(': ');
      i > 0 && i <= _maxNameLength;
      i = text.indexOf(': ', i + 1)
    ) {
      if (end == 0 || (isKnownName?.call(text.substring(0, i)) ?? false)) {
        end = i;
      }
    }
    if (end > 0) {
      return (
        senderName: text.substring(0, end),
        text: text.substring(end + 2),
      );
    }

    // MeshCore always puts a space after the colon, but others might not.
    final colon = text.indexOf(':');
    if (colon > 0 && colon <= _maxNameLength && colon < text.length - 1) {
      final name = text.substring(0, colon);
      if (isClearName(name)) {
        return (senderName: name, text: text.substring(colon + 1));
      }
    }
    return (senderName: unknown, text: text);
  }

  /// Splits a reply, `@[<name>] <message>`. Null if [text] is not one.
  static ({String senderName, String text})? splitReply(String text) {
    if (!text.startsWith('@[')) return null;
    ({String senderName, String text})? first;
    for (final end in RegExp(r'\]\s+(?=\S)').allMatches(text, 3)) {
      final name = text.substring(2, end.start);
      if (name.length > _maxNameLength) break;
      final reply = (senderName: name, text: text.substring(end.end));
      // The name can have brackets of its own: "@[[CERT] Bo] on my way".
      if (_hasPairedBrackets(name)) return reply;
      first ??= reply;
    }
    return first;
  }

  static bool _hasPairedBrackets(String name) {
    var open = 0;
    for (final char in name.split('')) {
      if (char == '[') open++;
      if (char == ']' && --open < 0) return false;
    }
    return open == 0;
  }
}
