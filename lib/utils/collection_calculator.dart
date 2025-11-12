// lib/utils/collection_calculator.dart
class CollectionCalculator {
  static Map<String, dynamic> getTodayCollection(List<Map<String, dynamic>> loans,int uid) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    int count = 0;
    double amount = 0.0;

    for (final loan in loans) {
      final payments = loan['payments'];

      // Check if payments is a List
      if (payments is List) {
        for (final payment in payments) {
          final paymentDateStr = payment['created_at']?.toString();
          final paymentAmountStr = payment['pay_amount']?.toString();

          final paymentDate = DateTime.tryParse(paymentDateStr ?? '');
          final paymentAmount = double.tryParse(paymentAmountStr ?? '0') ?? 0;

          if (paymentDate != null &&
              paymentDate.year == today.year &&
              paymentDate.month == today.month &&
              paymentDate.day == today.day && payment['created_by'] == uid) {
            count++;
            amount += paymentAmount;
          }
        }
      }
    }

    return {
      'count': count,
      'amount': amount,
    };
  }
}
