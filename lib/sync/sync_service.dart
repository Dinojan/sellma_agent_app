// lib/sync/sync_service.dart
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../api/con.dart';
import '../hive/user_prefs.dart';
import '../hive/customer_prefs.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  Timer? _syncTimer;
  static const Duration _syncInterval = Duration(seconds: 5);

  void startAutoSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(_syncInterval, (_) => _syncIfOnline());
    _syncIfOnline(); // Initial sync
  }

  void stopAutoSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  Future<void> _syncIfOnline() async {
    final connectivity = Connectivity();
    final result = await connectivity.checkConnectivity();
    final hasInternet = result.contains(ConnectivityResult.mobile) ||
        result.contains(ConnectivityResult.wifi);

    if (!hasInternet) {
      print('Sync skipped: No internet');
      return;
    }

    final user = await UserPrefs.getUserInfo();
    final uId = user?['id']?.toString();
    if (uId == null) return;
    // print(uId);

    print('Auto-syncing ...');
     await getAllCustomers(uId);
    final loanRes = await getAllLoans(uId);
    if (loanRes['status'] == 'success') {
      print('Auto-sync loans: ${loanRes['loans'].length} loans');
    }
  }

  // Manual trigger
  static Future<void> triggerSync() async {
    await SyncService()._syncIfOnline();
  }
}