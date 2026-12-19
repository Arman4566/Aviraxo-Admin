/// The server stores money as integer paise; screens work in rupees.
int toPaise(num rupees) => (rupees * 100).round();
double toRupees(num paise) => paise / 100.0;

/// Numbers from the server may arrive as numbers or strings.
num asNum(dynamic v) => v is num ? v : (num.tryParse('${v ?? 0}') ?? 0);

/// 1234567.5 -> ₹12,34,567.50 (Indian digit grouping). Whole rupees are shown without ".00".
String rupees(num value) {
  final neg = value < 0;
  final cents = (value.abs() * 100).round();
  final whole = cents ~/ 100;
  final frac = cents % 100;
  var s = whole.toString();
  if (s.length > 3) {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    s = '${parts.join(',')},$last3';
  }
  final dec = frac == 0 ? '' : '.${frac.toString().padLeft(2, '0')}';
  return '${neg ? '-' : ''}₹$s$dec';
}

/// Paise -> "₹1,234.50"
String inr(num paise) => rupees(paise / 100);

/// 5.0 -> "5", 2.5 -> "2.5"
String qtyText(num q) => q == q.roundToDouble() ? q.round().toString() : q.toString();

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String dmy(DateTime d) => '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

DateTime dayOf(dynamic v) {
  final s = '${v ?? ''}';
  return DateTime.tryParse(s.length >= 10 ? s.substring(0, 10) : s) ?? DateTime.now();
}
