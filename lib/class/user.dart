import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:path_provider/path_provider.dart';

class UserPrefs {
  static const String _fileName = "user_info.json";

  static Future<File> _getFile() async {
    WidgetsFlutterBinding.ensureInitialized();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  static Future<void> saveUserInfo(Map<String, dynamic> userInfo) async {
    final file = await _getFile();
    await file.writeAsString(jsonEncode(userInfo));
    print("✅ User info saved to file");
  }

  static Future<Map<String, dynamic>?> getUserInfo() async {
    final file = await _getFile();
    if (!(await file.exists())) return null;
    final jsonString = await file.readAsString();
    return jsonDecode(jsonString);
  }

  static Future<void> clearUserInfo() async {
    final file = await _getFile();
    if (await file.exists()) await file.delete();
    print("🗑️ User info deleted");
  }
}
/*import 'dart:convert';

class UserPrefs {
  static const String _userKey = "user_info";

  // Temporary in-memory storage
  static Map<String, dynamic>? _tempUser;

  /// Save user info (temporarily)
  static Future<void> saveUserInfo(Map<String, dynamic> userInfo) async {
    try {
      _tempUser = Map<String, dynamic>.from(userInfo); // store a copy
      print("✅ User info saved temporarily: $_tempUser");
    } catch (e, stacktrace) {
      print("❌ Error saving user info temporarily: $e");
      print(stacktrace);
    }
  }

  /// Get user info
  static Future<Map<String, dynamic>?> getUserInfo() async {
    try {
      if (_tempUser == null) return null;
      return Map<String, dynamic>.from(_tempUser!); // return a copy
    } catch (e, stacktrace) {
      print("❌ Error retrieving user info temporarily: $e");
      print(stacktrace);
      return null;
    }
  }

  /// Remove user info
  static Future<void> clearUserInfo() async {
    try {
      _tempUser = null;
      print("🗑️ User info cleared from temporary storage");
    } catch (e) {
      print("❌ Error clearing temporary user info: $e");
    }
  }
}*/

/*import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class UserPrefs {
  static const String _userKey = "user_info";

  /// Save user info (Map or Array)
  /*static Future<void> saveUserInfo(Map<String, dynamic> userInfo) async {
   final prefs = await SharedPreferences.getInstance();
    String jsonString = jsonEncode(userInfo); // ✅ convert map to JSON
   await prefs.setString(_userKey, jsonString);
  }*/
  static Future<void> saveUserInfo(Map<String, dynamic> userInfo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String jsonString = jsonEncode(userInfo); // convert map to JSON
      await prefs.setString(_userKey, jsonString);
      // Optional debug log
      print("✅ User info saved: $jsonString");
    } catch (e, stacktrace) {
      print("❌ Error saving user info: $e");
      print(stacktrace);
    }
  }




  static Future<Map<String, dynamic>?> getUserInfo() async {
    try {
    final prefs = await SharedPreferences.getInstance();
    String? jsonString = prefs.getString(_userKey);

   if (jsonString == null) return null;


      return  jsonDecode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      // if corrupted data
      return null;
    }
  }

  /// Remove user info
  static Future<void> clearUserInfo() async {
    try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
    } catch (e) {}

  }
}*/
