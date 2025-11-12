// lib/hive/user_prefs.dart
import 'package:hive_flutter/hive_flutter.dart';

class UserPrefs {
  static const String _boxName = 'user_prefs';
  static const String _keyUser = 'user_info';

  static Future<void> saveUserInfo(Map<String, dynamic> user) async {
    final box = await Hive.openBox(_boxName);
    await box.put(_keyUser, user);
  }

  static Future<Map<String, dynamic>?> getUserInfo() async {
    final box = await Hive.openBox(_boxName);
    final data = box.get(_keyUser);
    return data is Map ? Map<String, dynamic>.from(data) : null;
  }

  static Future<bool> isLoggedIn() async {
    final user = await getUserInfo();
    return user != null;
  }
  static Future<String?> getAgentName() async {
    final box = await Hive.openBox('user_prefs');
    final user = box.get('user_info');
    return user?['username'] ?? user?['mobile'] ?? 'Agent';
  }
  static Future<void> logout() async {
    final box = await Hive.openBox(_boxName);
    await box.delete(_keyUser);
  }
}