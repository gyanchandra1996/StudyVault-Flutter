import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';

class UserProfileRepo {
  static const _key = 'user_local_profile_aarna_v1';
  static const _registeredKey = 'user_is_registered_v1';
  static const _profilesListKey = 'user_local_profiles_list_v1';
  static const _activeProfileIdKey = 'user_active_profile_id_v1';

  static UserProfile? _cachedProfile;
  static List<UserProfile>? _cachedProfiles;

  Future<List<UserProfile>> getAllProfiles() async {
    if (_cachedProfiles != null && _cachedProfiles!.isNotEmpty) {
      return List.unmodifiable(_cachedProfiles!);
    }
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getString(_profilesListKey);
    if (rawList != null && rawList.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawList) as List<dynamic>;
        final legacyLock = prefs.getBool('isLockEnabled') ?? false;
        final legacyBio = prefs.getBool('isBiometricEnabled') ?? false;
        final list = <UserProfile>[];
        for (int i = 0; i < decoded.length; i++) {
          final map = Map<String, dynamic>.from(decoded[i] as Map);
          var parsed = UserProfile.fromMap(map);
          if (i == 0 &&
              !map.containsKey('isLockEnabled') &&
              !map.containsKey('isBiometricEnabled')) {
            parsed = parsed.copyWith(
              isLockEnabled: legacyLock,
              isBiometricEnabled: legacyBio,
            );
          }
          list.add(parsed);
        }
        if (list.isNotEmpty) {
          _cachedProfiles = list;
          return List.unmodifiable(list);
        }
      } catch (_) {}
    }

    // One-time transparent migration from legacy single-profile storage
    final jsonStr = prefs.getString(_key);
    final isReg = prefs.getBool(_registeredKey) ?? false;
    final legacyPin = prefs.getString('lockPin') ?? '';
    final legacyLock = prefs.getBool('isLockEnabled') ?? false;
    final legacyBio = prefs.getBool('isBiometricEnabled') ?? false;
    UserProfile initial;
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final map = jsonDecode(jsonStr) as Map<String, dynamic>;
        final parsed = UserProfile.fromMap(map);
        initial = parsed.copyWith(
          id: parsed.id.isNotEmpty ? parsed.id : 'default',
          pin: parsed.pin.isNotEmpty ? parsed.pin : legacyPin,
          isLockEnabled: map.containsKey('isLockEnabled')
              ? parsed.isLockEnabled
              : legacyLock,
          isBiometricEnabled: map.containsKey('isBiometricEnabled')
              ? parsed.isBiometricEnabled
              : legacyBio,
          isRegistered: isReg ? true : parsed.isRegistered,
        );
      } catch (_) {
        initial = UserProfile(
          id: 'default',
          pin: legacyPin,
          isLockEnabled: legacyLock,
          isBiometricEnabled: legacyBio,
          isRegistered: isReg,
        );
      }
    } else {
      initial = UserProfile(
        id: 'default',
        pin: legacyPin,
        isLockEnabled: legacyLock,
        isBiometricEnabled: legacyBio,
        isRegistered: isReg,
      );
    }

    _cachedProfiles = [initial];
    if (initial.name.isNotEmpty || isReg) {
      await _persistList(prefs, _cachedProfiles!);
      await prefs.setString(_activeProfileIdKey, initial.id);
    }
    return List.unmodifiable(_cachedProfiles!);
  }

  Future<String> getActiveProfileId() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString(_activeProfileIdKey);
    if (savedId != null && savedId.isNotEmpty) return savedId;
    final list = await getAllProfiles();
    return list.isNotEmpty ? list.first.id : 'default';
  }

  Future<UserProfile> getProfile() async {
    if (_cachedProfile != null) return _cachedProfile!;
    final prefs = await SharedPreferences.getInstance();
    final isReg = prefs.getBool(_registeredKey) ?? false;
    final list = await getAllProfiles();
    final activeId = await getActiveProfileId();
    final match = list.firstWhere(
      (p) => p.id == activeId,
      orElse: () => list.first,
    );
    _cachedProfile = match.copyWith(isRegistered: isReg);
    return _cachedProfile!;
  }

  Future<bool> saveProfile(UserProfile profile) async {
    return upsertProfile(profile, makeActive: true);
  }

  Future<bool> upsertProfile(UserProfile profile,
      {bool makeActive = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final current = List<UserProfile>.from(await getAllProfiles());
    final idx = current.indexWhere((p) => p.id == profile.id);
    if (idx >= 0) {
      current[idx] = profile;
    } else {
      current.add(profile);
    }
    _cachedProfiles = current;
    await _persistList(prefs, current);

    if (makeActive) {
      _cachedProfile = profile;
      await prefs.setString(_activeProfileIdKey, profile.id);
      await prefs.setBool(_registeredKey, profile.isRegistered);
      return await prefs.setString(_key, jsonEncode(profile.toMap()));
    }
    return true;
  }

  Future<UserProfile> setActiveProfile(String profileId,
      {bool? isRegisteredOverride}) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getAllProfiles();
    final match = list.firstWhere(
      (p) => p.id == profileId,
      orElse: () => list.first,
    );
    final effectiveReg =
        isRegisteredOverride ?? (prefs.getBool(_registeredKey) ?? false);
    final target = match.copyWith(isRegistered: effectiveReg);
    _cachedProfile = target;
    await prefs.setString(_activeProfileIdKey, target.id);
    await prefs.setBool(_registeredKey, target.isRegistered);
    await prefs.setString(_key, jsonEncode(target.toMap()));
    return target;
  }

  Future<List<UserProfile>> deleteProfile(String profileId) async {
    final prefs = await SharedPreferences.getInstance();
    final current = List<UserProfile>.from(await getAllProfiles());
    if (current.length <= 1) {
      return List.unmodifiable(current);
    }
    current.removeWhere((p) => p.id == profileId);
    _cachedProfiles = current;
    await _persistList(prefs, current);

    final activeId = await getActiveProfileId();
    if (activeId == profileId) {
      await setActiveProfile(current.first.id);
    }
    return List.unmodifiable(current);
  }

  Future<void> _persistList(
      SharedPreferences prefs, List<UserProfile> list) async {
    await prefs.setString(
      _profilesListKey,
      jsonEncode(list.map((p) => p.toMap()).toList()),
    );
  }

  Future<bool> isRegistered() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_registeredKey) ?? false;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_registeredKey, false);
    if (_cachedProfile != null) {
      final loggedOut = _cachedProfile!.copyWith(isRegistered: false);
      _cachedProfile = loggedOut;
      await upsertProfile(loggedOut, makeActive: true);
    }
  }

  void clearCache() {
    _cachedProfile = null;
    _cachedProfiles = null;
  }

  Future<UserProfile> reloadProfileCache() async {
    _cachedProfile = null;
    _cachedProfiles = null;
    return getProfile();
  }

  Future<void> clearProfile() async {
    _cachedProfile = null;
    _cachedProfiles = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove(_profilesListKey);
    await prefs.remove(_activeProfileIdKey);
    await prefs.setBool(_registeredKey, false);
    await prefs.remove('user_profile_data');
    await prefs.setBool('isRegistered', false);
  }
}
