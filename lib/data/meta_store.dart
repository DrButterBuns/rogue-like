import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../logic/meta.dart';

/// Loads and saves [MetaProgress] on the device.
abstract class MetaStore {
  Future<MetaProgress> load();
  Future<void> save(MetaProgress progress);
}

/// Saves to shared_preferences (localStorage on the web, so progress
/// survives closing the browser tab).
class PrefsMetaStore implements MetaStore {
  static const _key = 'meta_progress_v1';

  @override
  Future<MetaProgress> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return MetaProgress();
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return MetaProgress();
      return MetaProgress.fromJson(json);
    } catch (_) {
      // Corrupt or unavailable storage: start fresh rather than crash.
      return MetaProgress();
    }
  }

  @override
  Future<void> save(MetaProgress progress) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(progress.toJson()));
    } catch (_) {
      // Saving is best effort; the game keeps running.
    }
  }
}

/// Keeps progress in memory only. For tests.
class MemoryMetaStore implements MetaStore {
  MemoryMetaStore([MetaProgress? initial]) : _saved = initial?.toJson();

  Map<String, dynamic>? _saved;
  int saves = 0;

  @override
  Future<MetaProgress> load() async =>
      _saved == null ? MetaProgress() : MetaProgress.fromJson(_saved!);

  @override
  Future<void> save(MetaProgress progress) async {
    saves++;
    _saved = progress.toJson();
  }
}
