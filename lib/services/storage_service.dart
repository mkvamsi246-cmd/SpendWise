import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_expense_data.dart';
import '../models/user_profile.dart';

/// Local JSON persistence backed by [SharedPreferences].
///
/// Profiles are stored under [profilesKey] (`expense_profiles`), the active
/// profile name under [lastUserKey] (`expense_last_user`), and each user's
/// data under `expense_<normalizedName>`.
class StorageService {
  StorageService(this._prefs);

  static const String profilesKey = 'expense_profiles';
  static const String lastUserKey = 'expense_last_user';
  static const String userDataPrefix = 'expense_';

  final SharedPreferences _prefs;

  Timer? _debounceTimer;
  String? _pendingUserName;
  UserExpenseData? _pendingUserData;

  final Set<String> _corruptedKeys = <String>{};

  /// Keys whose JSON failed to decode during load, used to offer recovery UI.
  List<String> get corruptedKeys => List<String>.unmodifiable(_corruptedKeys);

  /// Whether any stored SpendWise key contained corrupted JSON.
  bool get hasCorruptedData => _corruptedKeys.isNotEmpty;

  /// Builds the per-user SharedPreferences key.
  static String userKey(String name) =>
      '$userDataPrefix${normalizeProfileName(name)}';

  /// Loads saved profiles, safely ignoring corrupted JSON or malformed entries.
  Future<List<UserProfile>> loadProfiles() async {
    final String? raw = _prefs.getString(profilesKey);
    if (raw == null || raw.trim().isEmpty) {
      return <UserProfile>[];
    }

    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        _corruptedKeys.add(profilesKey);
        return <UserProfile>[];
      }

      final Map<String, UserProfile> deduped = <String, UserProfile>{};
      for (final dynamic item in decoded) {
        if (item is Map) {
          final UserProfile profile = UserProfile.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (profile.name.isNotEmpty) {
            deduped[profile.normalizedName] = profile;
          }
        } else if (item is String && item.trim().isNotEmpty) {
          final UserProfile profile = UserProfile(
            name: item.trim(),
            createdAt: DateTime.now(),
          );
          deduped[profile.normalizedName] = profile;
        }
      }
      _corruptedKeys.remove(profilesKey);
      return deduped.values.toList();
    } catch (_) {
      _corruptedKeys.add(profilesKey);
      return <UserProfile>[];
    }
  }

  /// Persists the list of user profiles as JSON under [profilesKey].
  Future<void> saveProfiles(List<UserProfile> profiles) async {
    final String encoded = jsonEncode(
      profiles.map((UserProfile p) => p.toJson()).toList(),
    );
    await _prefs.setString(profilesKey, encoded);
    _corruptedKeys.remove(profilesKey);
  }

  /// Returns the last-used profile name, or null if logged out.
  String? loadLastUser() {
    final String? raw = _prefs.getString(lastUserKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return raw.trim();
  }

  /// Stores or clears the last-used profile name.
  Future<void> saveLastUser(String? name) async {
    if (name == null || name.trim().isEmpty) {
      await _prefs.remove(lastUserKey);
    } else {
      await _prefs.setString(lastUserKey, name.trim());
    }
  }

  /// Loads a user's [UserExpenseData], returning empty data if missing or corrupted.
  Future<UserExpenseData> loadUserData(String name) async {
    final String normalized = normalizeProfileName(name);
    if (normalized.isEmpty) {
      return UserExpenseData.empty();
    }

    final String key = userKey(normalized);
    final String? raw = _prefs.getString(key);
    if (raw == null || raw.trim().isEmpty) {
      return UserExpenseData.empty();
    }

    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map) {
        _corruptedKeys.add(key);
        return UserExpenseData.empty();
      }
      _corruptedKeys.remove(key);
      return UserExpenseData.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      _corruptedKeys.add(key);
      return UserExpenseData.empty();
    }
  }

  /// Immediately persists [data] under `expense_<normalizedName>`.
  Future<void> saveUserData(String name, UserExpenseData data) async {
    final String normalized = normalizeProfileName(name);
    if (normalized.isEmpty) return;

    if (_pendingUserName == normalized) {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      _pendingUserName = null;
      _pendingUserData = null;
    }

    final String key = userKey(normalized);
    await _prefs.setString(key, jsonEncode(data.toJson()));
    _corruptedKeys.remove(key);
  }

  /// Schedules a debounced save for [name] so rapid edits coalesce cleanly.
  void saveUserDataDebounced(
    String name,
    UserExpenseData data, {
    Duration delay = const Duration(milliseconds: 350),
  }) {
    final String normalized = normalizeProfileName(name);
    if (normalized.isEmpty) return;

    if (_pendingUserName != null && _pendingUserName != normalized) {
      unawaited(flushPendingSaves());
    }

    _pendingUserName = normalized;
    _pendingUserData = data;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(delay, () {
      unawaited(flushPendingSaves());
    });
  }

  /// Immediately writes any pending debounced user snapshot to disk.
  Future<void> flushPendingSaves() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;

    final String? name = _pendingUserName;
    final UserExpenseData? data = _pendingUserData;
    _pendingUserName = null;
    _pendingUserData = null;

    if (name != null && data != null) {
      final String key = userKey(name);
      await _prefs.setString(key, jsonEncode(data.toJson()));
      _corruptedKeys.remove(key);
    }
  }

  /// Removes only the keys flagged as corrupted so healthy profiles stay intact.
  Future<void> clearCorruptedKeys() async {
    for (final String key in _corruptedKeys.toList()) {
      await _prefs.remove(key);
    }
    _corruptedKeys.clear();
  }

  /// Clears all SpendWise keys from [SharedPreferences].
  Future<void> resetAllData() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pendingUserName = null;
    _pendingUserData = null;

    final Set<String> keys = _prefs.getKeys();
    for (final String key in keys) {
      if (key == profilesKey ||
          key == lastUserKey ||
          key.startsWith(userDataPrefix)) {
        await _prefs.remove(key);
      }
    }
    _corruptedKeys.clear();
  }

  void dispose() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }
}
