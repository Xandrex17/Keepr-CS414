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
