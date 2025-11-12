// lib/hive/loans_prefs.dart
import 'package:hive_flutter/hive_flutter.dart';

class LoansPrefs {
  static const String _boxName = 'loans_data';
  static const String _keyLoans = 'all_loans';
  static const String _keyPayments = 'all_payments_cache';
  static const String _keyLastSync = 'last_loan_sync';
  static const String _keyPaymentsLastSync = 'last_payments_sync';

  // Helper method to safely convert dynamic maps to Map<String, dynamic>
  static Map<String, dynamic> _safeCastMap(dynamic map) {
    if (map is Map<String, dynamic>) {
      return map;
    } else if (map is Map) {
      return Map<String, dynamic>.from(map);
    }
    return {};
  }

  static List<Map<String, dynamic>> _safeCastList(dynamic list) {
    if (list is List<Map<String, dynamic>>) {
      return list;
    } else if (list is List) {
      return list.map((item) => _safeCastMap(item)).toList();
    }
    return [];
  }

  // ──────────────────────────────────────────────────────────────
  // Save loans from API
  // ──────────────────────────────────────────────────────────────
  static Future<void> saveLoans(List<Map<String, dynamic>> loans) async {
    final box = await Hive.openBox(_boxName);

    // Ensure all nested structures are properly converted before saving
    final safeLoans = loans.map((loan) {
      final safeLoan = _safeCastMap(loan);

      // Safely handle customer data
      if (safeLoan.containsKey('customer')) {
        safeLoan['customer'] = _safeCastMap(safeLoan['customer']);
      }

      // Safely handle payments array
      if (safeLoan.containsKey('payments')) {
        safeLoan['payments'] = _safeCastList(safeLoan['payments']);
      }

      return safeLoan;
    }).toList();

    await box.put(_keyLoans, safeLoans);
    await box.put(_keyLastSync, DateTime.now().toIso8601String());

    // Pre-process and cache payments for faster access
    await _cacheAllPayments(safeLoans);

    print('Saved ${safeLoans.length} loans to Hive');
  }

  // NEW: Cache payments for faster retrieval
  static Future<void> _cacheAllPayments(List<Map<String, dynamic>> loans) async {
    final box = await Hive.openBox(_boxName);
    final List<Map<String, dynamic>> payments = [];

    // Process loans in batches to avoid blocking
    for (int i = 0; i < loans.length; i++) {
      final loan = loans[i];
      final loanMap = _safeCastMap(loan);

      final String loanId = (loanMap['loan_id']?.toString() ??
          loanMap['id']?.toString() ?? 'N/A');

      final Map<String, dynamic>? customerMap = _safeCastMap(loanMap['customer']);
      final String customerName = (customerMap?['c_name']?.toString() ?? 'Unknown Customer');

      final rawPayments = loanMap['payments'];

      if (rawPayments is List && rawPayments.isNotEmpty) {
        final List<Map<String, dynamic>> safePayments = _safeCastList(rawPayments);

        for (final p in safePayments) {
          final Map<String, dynamic> pay = _safeCastMap(p);

          // FIXED: Extract payment amount with multiple possible keys
          final double amount = extractDouble(pay, [
            'pay_amount',        // From your SQL query
            'amount',           // Common alternative
            'payment_amount',   // Another common alternative
            'paid_amount',      // Another possibility
            'installment'       // Fallback
          ]) ?? 0.0;

          final String createdAt = (pay['created_at']?.toString() ??
              pay['payment_date']?.toString() ??
              pay['date']?.toString() ?? '');

          payments.add({
            'loanId': loanId,
            'customerName': customerName,
            'amount': amount,
            'createdAt': createdAt,
            'paymentId': pay['id']?.toString() ?? 'N/A',
            'paymentType': pay['payment_type']?.toString() ?? 'cash',
            'status': 'completed',
          });

          // Debug print to check payment data
          if (amount == 0.0) {
            print('⚠️ Zero amount payment detected:');
            print('  Payment ID: ${pay['id']}');
            print('  Payment keys: ${pay.keys}');
            print('  Payment data: $pay');
          }
        }
      }

      // Yield control every 50 loans to prevent UI blocking
      if (i % 50 == 0) {
        await Future.delayed(Duration.zero);
      }
    }

    // Sort by date (newest first)
    payments.sort((a, b) => (b['createdAt'] ?? '').compareTo(a['createdAt'] ?? ''));

    // Cache the processed payments
    await box.put(_keyPayments, payments);
    await box.put(_keyPaymentsLastSync, DateTime.now().toIso8601String());

    print('Cached ${payments.length} payments for faster access');

    // Print summary of payments with amounts
    final totalAmount = payments.fold(0.0, (sum, payment) => sum + (payment['amount'] as double));
    final nonZeroPayments = payments.where((p) => p['amount'] > 0).length;
    print('💰 Payment Summary:');
    print('   Total payments: ${payments.length}');
    print('   Non-zero payments: $nonZeroPayments');
    print('   Zero amount payments: ${payments.length - nonZeroPayments}');
    print('   Total amount: Rs.${totalAmount.toStringAsFixed(2)}');
  }

  // OPTIMIZED: Get ALL payments from cache
  static Future<List<Map<String, dynamic>>> getAllPayments() async {
    final box = await Hive.openBox(_boxName);

    // First try to get from cache
    final cachedPayments = box.get(_keyPayments);
    if (cachedPayments is List && cachedPayments.isNotEmpty) {
      print('Loading ${cachedPayments.length} payments from cache');
      return _safeCastList(cachedPayments);
    }

    // Fallback: process from loans (with loading indicator)
    print('Cache empty, processing payments from loans...');
    final allLoans = await getLoans();
    return await _processPaymentsFromLoans(allLoans);
  }

  // Process payments from loans (with progress reporting)
  static Future<List<Map<String, dynamic>>> _processPaymentsFromLoans(List<Map<String, dynamic>> loans) async {
    final List<Map<String, dynamic>> payments = [];

    for (int i = 0; i < loans.length; i++) {
      final loan = loans[i];
      final loanMap = _safeCastMap(loan);

      final String loanId = (loanMap['loan_id']?.toString() ??
          loanMap['id']?.toString() ?? 'N/A');

      final Map<String, dynamic>? customerMap = _safeCastMap(loanMap['customer']);
      final String customerName = (customerMap?['c_name']?.toString() ?? 'Unknown Customer');

      final rawPayments = loanMap['payments'];

      if (rawPayments is List && rawPayments.isNotEmpty) {
        final List<Map<String, dynamic>> safePayments = _safeCastList(rawPayments);

        for (final p in safePayments) {
          final Map<String, dynamic> pay = _safeCastMap(p);

          // FIXED: Extract payment amount with multiple possible keys
          final double amount = extractDouble(pay, [
            'pay_amount',        // From your SQL query
            'amount',           // Common alternative
            'payment_amount',   // Another common alternative
            'paid_amount',      // Another possibility
            'installment'       // Fallback
          ]) ?? 0.0;

          final String createdAt = (pay['created_at']?.toString() ??
              pay['payment_date']?.toString() ??
              pay['date']?.toString() ?? '');

          payments.add({
            'loanId': loanId,
            'customerName': customerName,
            'amount': amount,
            'createdAt': createdAt,
            'paymentId': pay['id']?.toString() ?? 'N/A',
            'paymentType': pay['payment_type']?.toString() ?? 'cash',
            'status': 'completed',
          });
        }
      }

      // Report progress for large datasets
      if (loans.length > 100 && i % 20 == 0) {
        await Future.delayed(Duration.zero); // Yield control
      }
    }

    // Sort by date (newest first)
    payments.sort((a, b) => (b['createdAt'] ?? '').compareTo(a['createdAt'] ?? ''));

    // Cache for next time
    final box = await Hive.openBox(_boxName);
    await box.put(_keyPayments, payments);

    return payments;
  }

  // Get limited payments for faster loading
  static Future<List<Map<String, dynamic>>> getRecentPayments({int limit = 100}) async {
    final allPayments = await getAllPayments();
    return allPayments.take(limit).toList();
  }

  // Get today's payments only
  static Future<List<Map<String, dynamic>>> getTodayPayments() async {
    final allPayments = await getAllPayments();
    final today = DateTime.now();

    return allPayments.where((payment) {
      final dateStr = payment['createdAt']?.toString() ?? '';
      final date = DateTime.tryParse(dateStr);
      if (date == null) return false;

      return date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
    }).toList();
  }

  // Clear payments cache
  static Future<void> clearPaymentsCache() async {
    final box = await Hive.openBox(_boxName);
    await box.delete(_keyPayments);
    await box.delete(_keyPaymentsLastSync);
  }

  // ──────────────────────────────────────────────────────────────
  // Get ALL cached loans
  // ──────────────────────────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> getLoans() async {
    final box = await Hive.openBox(_boxName);
    final data = box.get(_keyLoans);

    if (data is List) {
      return data.map((item) {
        final loan = _safeCastMap(item);

        if (loan.containsKey('customer')) {
          loan['customer'] = _safeCastMap(loan['customer']);
        }

        if (loan.containsKey('payments')) {
          loan['payments'] = _safeCastList(loan['payments']);
        }

        return loan;
      }).toList();
    }
    return [];
  }

  // ──────────────────────────────────────────────────────────────
  // Get ONLY ACTIVE loans (outstanding > 0)
  // ──────────────────────────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> getActiveLoans() async {
    final allLoans = await getLoans();

    return allLoans.where((loan) {
      final payable = extractDouble(loan, [
        'total_payable', 'totalPayable', 'amount', 'loan_amount', 'loanAmount', 'principal',
      ]);

      final paid = extractDouble(loan, [
        'total_paid', 'totalPaid', 'paid', 'amount_paid', 'amountPaid', 'paid_amount', 'payment',
      ]);

      if (payable == null || paid == null) return false;

      final outstanding = payable - paid;
      return outstanding > 0.0001;
    }).toList();
  }

  // ──────────────────────────────────────────────────────────────
  // Helper: Extract double from multiple possible keys
  // ──────────────────────────────────────────────────────────────
  static double? extractDouble(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value == null) continue;

      if (value is num) return value.toDouble();
      if (value is String) {
        // Try to parse the string as double
        final parsed = double.tryParse(value);
        if (parsed != null) return parsed;

        // If it contains non-numeric characters, try to extract numbers
        final numericString = value.replaceAll(RegExp(r'[^0-9.]'), '');
        if (numericString.isNotEmpty) {
          final numericParsed = double.tryParse(numericString);
          if (numericParsed != null) return numericParsed;
        }
      }
    }
    return null;
  }

  // ──────────────────────────────────────────────────────────────
  // Utility Methods
  // ──────────────────────────────────────────────────────────────
  static Future<bool> hasLoans() async {
    final loans = await getLoans();
    return loans.isNotEmpty;
  }

  static Future<String?> getLastSyncTime() async {
    final box = await Hive.openBox(_boxName);
    return box.get(_keyLastSync);
  }

  static Future<void> clearLoans() async {
    final box = await Hive.openBox(_boxName);
    await box.delete(_keyLoans);
    await box.delete(_keyLastSync);
    await clearPaymentsCache();
  }

  // Check if payments cache is fresh (less than 1 hour old)
  static Future<bool> isPaymentsCacheFresh() async {
    final box = await Hive.openBox(_boxName);
    final lastSync = box.get(_keyPaymentsLastSync);
    if (lastSync is String) {
      final lastSyncTime = DateTime.tryParse(lastSync);
      if (lastSyncTime != null) {
        return DateTime.now().difference(lastSyncTime).inHours < 1;
      }
    }
    return false;
  }

  // Debug method to inspect payment structure
  static Future<void> debugPaymentStructure() async {
    final loans = await getLoans();
    if (loans.isNotEmpty) {
      final firstLoan = loans.first;
      print('🔍 Loan payment structure:');
      print('   Loan ID: ${firstLoan['loan_id'] ?? firstLoan['id']}');

      if (firstLoan.containsKey('payments')) {
        final payments = _safeCastList(firstLoan['payments']);
        if (payments.isNotEmpty) {
          final firstPayment = payments.first;
          print('   First payment keys: ${firstPayment.keys}');
          print('   First payment data: $firstPayment');

          // Test amount extraction
          final amount = extractDouble(firstPayment, [
            'pay_amount', 'amount', 'payment_amount', 'paid_amount', 'installment'
          ]);
          print('   Extracted amount: $amount');
        } else {
          print('   No payments found in first loan');
        }
      } else {
        print('   No payments key in first loan');
      }
    }
  }
}