import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps an unfinished registration form so a reload does not lose it.
abstract interface class DraftStore {
  Future<Map<String, Object?>?> load();

  Future<void> save(Map<String, Object?> draft);

  Future<void> clear();
}

/// Starts with an empty form when the person closed the app, for example from
/// the recent apps.
///
/// A phone that is short of memory can also close the app by itself, such as
/// while the camera is open. Only then does the phone give back [session], and
/// the form is kept.
Future<Map<String, Object?>?> loadDraftOnPhone(
  DraftStore store,
  Future<RestorationBucket?> session, {
  Duration wait = const Duration(seconds: 3),
}) async {
  const key = 'form_open';
  final bucket = await session.timeout(wait, onTimeout: () => null);
  final wasClosedByPhone = bucket?.contains(key) ?? false;
  bucket?.write(key, true);
  if (wasClosedByPhone) return store.load();
  await store.clear();
  return null;
}

/// Saves the form on this device only. Never pass it passwords, codes, exact
/// coordinates, or files: anyone using the device can read what is stored.
class DeviceDraftStore implements DraftStore {
  static const _key = 'registration_draft';
  static const _keepFor = Duration(days: 30);

  final _preferences = SharedPreferencesAsync();

  @override
  Future<Map<String, Object?>?> load() async {
    final stored = await _preferences.getString(_key);
    if (stored == null) return null;
    try {
      if (jsonDecode(stored)
          case {
            'savedAt': final int savedAt,
            'form': final Map<String, Object?> form,
          }) {
        final age = DateTime.now().difference(
          DateTime.fromMillisecondsSinceEpoch(savedAt),
        );
        if (age <= _keepFor) return form;
      }
    } on FormatException {
      // Unreadable data is removed below, the same as an expired form.
    }
    await clear();
    return null;
  }

  @override
  Future<void> save(Map<String, Object?> draft) => _preferences.setString(
        _key,
        jsonEncode({
          'savedAt': DateTime.now().millisecondsSinceEpoch,
          'form': draft,
        }),
      );

  @override
  Future<void> clear() => _preferences.remove(_key);
}
