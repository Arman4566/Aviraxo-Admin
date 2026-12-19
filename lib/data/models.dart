import '../core/format.dart';

/// A stock item from GET /api/items. Money fields are paise, stock is in pieces.
class ItemInfo {
  ItemInfo({
    required this.id,
    required this.name,
    this.category = '',
    this.unit = 'pcs',
    this.hsn = '',
    this.sku = '',
    this.location = '',
    this.purchasePrice = 0,
    this.sellingPrice = 0,
    this.gstRate = 0,
    this.gstEnabled = false,
    this.stockEnabled = true,
    this.stockQty = 0,
    this.lowStockLevel = 0,
  });

  final int id;
  final String name;
  final String category;
  final String unit;
  final String hsn;
  final String sku;
  final String location;
  final int purchasePrice;
  final int sellingPrice;
  final double gstRate;
  final bool gstEnabled;
  final bool stockEnabled;
  final double stockQty;
  final int lowStockLevel;

  factory ItemInfo.fromJson(Map<String, dynamic> j) => ItemInfo(
        id: asNum(j['id']).toInt(),
        name: '${j['name'] ?? ''}',
        category: '${j['category'] ?? ''}',
        unit: '${j['unit'] ?? 'pcs'}',
        hsn: '${j['hsn'] ?? ''}',
        sku: '${j['sku'] ?? ''}',
        location: '${j['location'] ?? ''}',
        purchasePrice: asNum(j['purchase_price']).toInt(),
        sellingPrice: asNum(j['selling_price']).toInt(),
        gstRate: asNum(j['gst_rate']).toDouble(),
        gstEnabled: j['gst_enabled'] == true,
        stockEnabled: j['stock_enabled'] != false,
        stockQty: asNum(j['stock_qty']).toDouble(),
        lowStockLevel: asNum(j['low_stock_level']).toInt(),
      );

  bool get isOut => stockEnabled && stockQty <= 0;
  bool get isLow => stockEnabled && stockQty > 0 && stockQty <= lowStockLevel;
}

/// A customer / supplier from GET /api/parties.
class PartyInfo {
  PartyInfo({required this.id, required this.name, this.phone = '', this.type = 'customer', this.gstin = '', this.state = ''});

  final int id;
  final String name;
  final String phone;
  final String type;
  final String gstin;
  final String state;

  factory PartyInfo.fromJson(Map<String, dynamic> j) => PartyInfo(
        id: asNum(j['id']).toInt(),
        name: '${j['name'] ?? ''}',
        phone: '${j['phone'] ?? ''}',
        type: '${j['type'] ?? 'customer'}',
        gstin: '${j['gstin'] ?? ''}',
        state: '${j['state'] ?? ''}',
      );

  bool get isSupplier => type == 'supplier' || type == 'both';
}
