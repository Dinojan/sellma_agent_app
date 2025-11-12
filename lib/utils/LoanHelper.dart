// lib/utils/loan_helper.dart
// Safe: Convert any map to Map<String, dynamic>
Map<String, dynamic> _toStringMap(dynamic map) {
  if (map is Map<String, dynamic>) return map;
  if (map is Map) {
    return map.map((k, v) => MapEntry(k.toString(), v));
  }
  return <String, dynamic>{};
}

// Safe: Parse double from any value
double? _parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}