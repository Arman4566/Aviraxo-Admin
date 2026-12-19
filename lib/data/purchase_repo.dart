import '../core/api_client.dart';
import '../core/format.dart';

class PurchaseLine {
  PurchaseLine({
    this.itemId,
    required this.name,
    this.unit = 'pcs',
    this.hsn = '',
    this.gstSlab = 0,
    this.qty = 1,
    this.rate = 0,
    this.discountIsPercent = true,
    this.discountValue = 0,
    this.lineTotal = 0,
  });

  int? itemId;
  String name;
  String unit;
  String hsn;
  double gstSlab;
  double qty; // pieces
  double rate; // rupees per piece
  bool discountIsPercent;
  double discountValue; // percent, or rupees when flat
  double lineTotal; // rupees, as calculated by the server

  PurchaseLine copy() => PurchaseLine(
        itemId: itemId,
        name: name,
        unit: unit,
        hsn: hsn,
        gstSlab: gstSlab,
        qty: qty,
        rate: rate,
        discountIsPercent: discountIsPercent,
        discountValue: discountValue,
        lineTotal: lineTotal,
      );

  factory PurchaseLine.fromJson(Map<String, dynamic> j) {
    final pct = j['discount_is_percent'] != false;
    final dv = asNum(j['discount_value']).toDouble();
    return PurchaseLine(
      itemId: j['item_id'] == null ? null : asNum(j['item_id']).toInt(),
      name: '${j['name'] ?? ''}',
      unit: '${j['unit'] ?? 'pcs'}',
      hsn: '${j['hsn'] ?? ''}',
      gstSlab: asNum(j['gst_slab']).toDouble(),
      qty: asNum(j['qty']).toDouble(),
      rate: toRupees(asNum(j['rate'])),
      discountIsPercent: pct,
      discountValue: pct ? dv : toRupees(dv),
      lineTotal: toRupees(asNum(j['line_total'])),
    );
  }

  Map<String, dynamic> toApi() => {
        'item_id': itemId,
        'name': name.trim(),
        'unit': unit.trim().isEmpty ? 'pcs' : unit.trim(),
        'hsn': hsn.trim(),
        'gst_slab': gstSlab,
        'qty': qty,
        'rate': toPaise(rate),
        'discount_is_percent': discountIsPercent,
        'discount_value': discountIsPercent ? discountValue : toPaise(discountValue),
        'tax_inclusive': false,
      };

  /// Rough line total for the screen while typing. The server's figure is the final one.
  double estimateFor(bool gst) {
    final base = qty * rate;
    final disc = discountIsPercent ? base * discountValue / 100 : discountValue;
    final taxable = (base - disc) < 0 ? 0.0 : base - disc;
    return gst ? taxable + taxable * gstSlab / 100 : taxable;
  }
}

class HistoryEntry {
  HistoryEntry(this.action, this.by, this.at);
  final String action;
  final String by;
  final DateTime at;
}

/// A supplier bill. Money is in rupees here; the server stores paise.
class Purchase {
  int id = 0;
  String billNo = '';
  DateTime billDate = DateTime.now();
  int? supplierId;
  String supplierName = '';
  String supplierPhone = '';
  String supplierGstin = '';
  bool gstEnabled = false;
  bool isInterstate = false;
  String notes = '';
  double subtotal = 0, discountTotal = 0, taxable = 0, cgst = 0, sgst = 0, igst = 0, taxTotal = 0;
  double grandTotal = 0, amountPaid = 0, balanceDue = 0;
  String paymentStatus = 'unpaid';
  String status = 'active';
  String cancelReason = '';
  int lineCount = 0;
  List<PurchaseLine> lines = [];
  List<HistoryEntry> history = [];

  bool get isCancelled => status == 'cancelled';

  Purchase();

  factory Purchase.fromJson(Map<String, dynamic> j) {
    double r(String k) => toRupees(asNum(j[k]));
    final p = Purchase()
      ..id = asNum(j['id']).toInt()
      ..billNo = '${j['bill_no'] ?? ''}'
      ..billDate = dayOf(j['bill_date'])
      ..supplierId = j['supplier_id'] == null ? null : asNum(j['supplier_id']).toInt()
      ..supplierName = '${j['supplier_name'] ?? ''}'
      ..supplierPhone = '${j['supplier_phone'] ?? ''}'
      ..supplierGstin = '${j['supplier_gstin'] ?? ''}'
      ..gstEnabled = j['gst_enabled'] == true
      ..isInterstate = j['is_interstate'] == true
      ..notes = '${j['notes'] ?? ''}'
      ..subtotal = r('subtotal')
      ..discountTotal = r('discount_total')
      ..taxable = r('taxable_value')
      ..cgst = r('cgst')
      ..sgst = r('sgst')
      ..igst = r('igst')
      ..taxTotal = r('tax_total')
      ..grandTotal = r('grand_total')
      ..amountPaid = r('amount_paid')
      ..balanceDue = r('balance_due')
      ..paymentStatus = '${j['payment_status'] ?? 'unpaid'}'
      ..status = '${j['status'] ?? 'active'}'
      ..cancelReason = '${j['cancel_reason'] ?? ''}'
      ..lineCount = asNum(j['line_count']).toInt();
    p.lines = [for (final l in (j['lines'] as List? ?? const [])) PurchaseLine.fromJson(l as Map<String, dynamic>)];
    p.history = [
      for (final h in (j['history'] as List? ?? const []))
        HistoryEntry(
          '${(h as Map)['action'] ?? ''}',
          '${h['by_name'] ?? ''}',
          DateTime.tryParse('${h['created_at']}')?.toLocal() ?? DateTime.now(),
        ),
    ];
    return p;
  }
}

class PurchaseList {
  PurchaseList(this.purchases, this.total, this.payable);
  final List<Purchase> purchases;
  final double total;
  final double payable;
}

class PurchaseRepo {
  Future<PurchaseList> list({DateTime? from, DateTime? to, bool includeCancelled = false}) async {
    final r = await ApiClient.I.get('/purchases', query: {
      if (from != null) 'from': ymd(from),
      if (to != null) 'to': ymd(to),
      'status': includeCancelled ? 'all' : 'active',
      'limit': 500,
    });
    final t = (r['totals'] as Map?) ?? const {};
    return PurchaseList(
      [for (final j in (r['purchases'] as List? ?? const [])) Purchase.fromJson(j as Map<String, dynamic>)],
      toRupees(asNum(t['total'])),
      toRupees(asNum(t['payable'])),
    );
  }

  Future<Purchase> get(int id) async => Purchase.fromJson((await ApiClient.I.get('/purchases/$id'))['purchase'] as Map<String, dynamic>);

  Map<String, dynamic> _body({
    required String billNo,
    required DateTime billDate,
    int? supplierId,
    String supplierName = '',
    required bool gst,
    required String notes,
    double? paid,
    required List<PurchaseLine> lines,
    bool? updatePrices,
  }) =>
      {
        'bill_no': billNo.trim(),
        'bill_date': ymd(billDate),
        'supplier_id': supplierId,
        'supplier_name': supplierName,
        'gst_enabled': gst,
        'notes': notes.trim(),
        if (paid != null) 'amount_paid': toPaise(paid),
        'update_prices': ?updatePrices,
        'lines': [for (final l in lines) l.toApi()],
      };

  Future<Purchase> create({
    required String billNo,
    required DateTime billDate,
    int? supplierId,
    String supplierName = '',
    required bool gst,
    required String notes,
    required double paid,
    required List<PurchaseLine> lines,
    bool updatePrices = true,
  }) async {
    final r = await ApiClient.I.post(
      '/purchases',
      _body(billNo: billNo, billDate: billDate, supplierId: supplierId, supplierName: supplierName, gst: gst, notes: notes, paid: paid, lines: lines, updatePrices: updatePrices),
    );
    return Purchase.fromJson(r['purchase'] as Map<String, dynamic>);
  }

  Future<Purchase> update(
    int id, {
    required String billNo,
    required DateTime billDate,
    int? supplierId,
    String supplierName = '',
    required bool gst,
    required String notes,
    required List<PurchaseLine> lines,
  }) async {
    final r = await ApiClient.I.put(
      '/purchases/$id',
      _body(billNo: billNo, billDate: billDate, supplierId: supplierId, supplierName: supplierName, gst: gst, notes: notes, lines: lines),
    );
    return Purchase.fromJson(r['purchase'] as Map<String, dynamic>);
  }

  Future<Purchase> pay(int id, double amount) async {
    final r = await ApiClient.I.post('/purchases/$id/payment', {'amount': toPaise(amount)});
    return Purchase.fromJson(r['purchase'] as Map<String, dynamic>);
  }

  Future<Purchase> cancel(int id, String reason) async {
    final r = await ApiClient.I.post('/purchases/$id/cancel', {'reason': reason.trim()});
    return Purchase.fromJson(r['purchase'] as Map<String, dynamic>);
  }
}
