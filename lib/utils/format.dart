import 'package:intl/intl.dart';

final _money = NumberFormat('#,##0.00');
final _day = DateFormat('MMMM d');

/// 150000 -> "1,500.00" (for display only)
String formatPeso(int centavos) => _money.format(centavos / 100);

/// 15000 -> "₱ 150.00", -15000 -> "-₱ 150.00"
String formatPesoSigned(int centavos) {
  final text = formatPeso(centavos.abs());
  return centavos < 0 ? '-₱ $text' : '₱ $text';
}

/// DateTime(2026, 10, 30) -> "October 30"
String formatDay(DateTime d) => _day.format(d);

/// Text for the amount field: 0 -> "", 5 -> ".05", 550 -> "5.50", 123456 -> "1,234.56"
String formatAmountField(int centavos) {
  if (centavos <= 0) return '';
  final text = formatPeso(centavos); // e.g. "0.05", "5.50", "1,234.56"
  return centavos < 100 ? text.substring(1) : text; // drop the leading 0
}