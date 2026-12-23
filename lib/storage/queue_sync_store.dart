import 'prefs_manager.dart';

/// Remembers when each radio last had no messages waiting for the app.
class QueueSyncStore {
  String _key(String radioKey) => 'queue_empty_at_${radioKey.substring(0, 10)}';

  DateTime? load(String radioKey) {
    if (radioKey.length < 10) return null;
    final ms = PrefsManager.instance.getInt(_key(radioKey));
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> save(String radioKey, DateTime emptyAt) async {
    if (radioKey.length < 10) return;
    await PrefsManager.instance.setInt(
      _key(radioKey),
      emptyAt.millisecondsSinceEpoch,
    );
  }
}
