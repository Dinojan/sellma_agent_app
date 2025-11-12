// lib/utils/loan_calculator.dart
class LoanCalculator {
  static int calculateOverdueLoans(List<Map<String, dynamic>> loans) {
    if (loans.isEmpty) return 0;

    int overdueCount = 0;
    final now = DateTime.now();

    for (final loan in loans) {
      final installment = double.tryParse(loan['installment']?.toString() ?? '0') ?? 0;
      final totalPaid = double.tryParse(loan['total_paid']?.toString() ?? '0') ?? 0;
      final totalPayable = double.tryParse(loan['total_payable']?.toString() ?? '0') ?? 0;
      final paymentType = loan['payment_type']?.toString().toLowerCase() ?? 'weekly';
      final payments = loan['payments'];

      if (installment <= 0 || totalPayable <= 0) continue;

      // Determine interval days
      int periodDays = switch (paymentType) {
        'daily' => 1,
        'weekly' => 7,
        'monthly' => 30,
        _ => 7,
      };

      // Get last payment date (if exists)
      DateTime? lastPaymentDate;
      if (payments is List && payments.isNotEmpty) {
        final safePayments = payments.map<Map<String, dynamic>>((p) {
          if (p is Map) {
            return p.map((key, value) => MapEntry(key.toString(), value));
          }
          return <String, dynamic>{};
        }).toList();

        safePayments.sort((a, b) =>
            b['created_at'].toString().compareTo(a['created_at'].toString()));

        lastPaymentDate = DateTime.tryParse(safePayments.first['created_at'] ?? '');
      }


      // If never paid, use created_at as baseline
      final createdAt = DateTime.tryParse(loan['created_at']?.toString() ?? '');
      final lastDate = lastPaymentDate ?? createdAt;
      if (lastDate == null) continue;

      // Expected next due date
      final nextDueDate = lastDate.add(Duration(days: periodDays));

      // Check overdue condition
      final isIncomplete = totalPaid < totalPayable;
      final isLate = now.isAfter(nextDueDate);

      if (isIncomplete && isLate) {
        overdueCount++;
      }
    }

    return overdueCount;
  }
}
