// lib/hive/customer_prefs.dart
import 'package:hive_flutter/hive_flutter.dart';

class CustomerPrefs {
  static const String _boxName = 'customer_data';
  static const String _keyCustomers = 'all_customers';
  static const String _keyLastSync = 'last_sync';

  // Save customers from API
  static Future<void> saveCustomers(List<Map<String, dynamic>> customers) async {
    final box = await Hive.openBox(_boxName);
    await box.put(_keyCustomers, customers);
    await box.put(_keyLastSync, DateTime.now().toIso8601String());
    print('Saved ${customers.length} customers to Hive');
  }

  // Get cached customers
  static Future<List<Map<String, dynamic>>> getCustomers() async {
    final box = await Hive.openBox(_boxName);
    final data = box.get(_keyCustomers);
    if (data is List) {
      return data.cast<Map<String, dynamic>>();
    }
    return [];
  }

  // Check if we have data
  static Future<bool> hasCustomers() async {
    final customers = await getCustomers();
    return customers.isNotEmpty;
  }

  // Get last sync time
  static Future<String?> getLastSyncTime() async {
    final box = await Hive.openBox(_boxName);
    return box.get(_keyLastSync);
  }

  // Clear cache (optional)
  static Future<void> clearCustomers() async {
    final box = await Hive.openBox(_boxName);
    await box.delete(_keyCustomers);
    await box.delete(_keyLastSync);
  }
}