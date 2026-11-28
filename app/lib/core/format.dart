import 'package:intl/intl.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _moneyExact = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _date = DateFormat('d MMM yyyy');
final _dateShort = DateFormat('EEE, d MMM');

String money(double v) => v == v.roundToDouble() ? _money.format(v) : _moneyExact.format(v);
String fmtDate(DateTime d) => _date.format(d);
String fmtDateShort(DateTime d) => _dateShort.format(d);

/// yyyy-MM-dd for the API.
String apiDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

double toDouble(dynamic v) => v is num ? v.toDouble() : double.parse('$v');
DateTime? parseDate(dynamic v) => v == null ? null : DateTime.parse('$v');

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 'non_veg' -> 'Non-veg', 'out_for_delivery' -> 'Out for delivery'
String label(String raw) {
  if (raw == 'non_veg') return 'Non-veg';
  final s = raw.replaceAll('_', ' ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const mealTypes = ['veg', 'non_veg', 'jain', 'mixed'];
const mealSlots = ['breakfast', 'lunch', 'dinner'];
