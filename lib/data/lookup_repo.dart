import '../core/api_client.dart';
import 'models.dart';

/// Items and suppliers, read and written through the Aviraxo server.
class LookupRepo {
  Future<List<ItemInfo>> items() async {
    final r = await ApiClient.I.get('/items');
    return [for (final j in (r['items'] as List? ?? const [])) ItemInfo.fromJson(j as Map<String, dynamic>)];
  }

  /// Creates (id == null) or updates an item. [body] uses the server's field names; money in paise.
  Future<ItemInfo> saveItem(int? id, Map<String, dynamic> body) async {
    final r = id == null ? await ApiClient.I.post('/items', body) : await ApiClient.I.put('/items/$id', body);
    return ItemInfo.fromJson(r['item'] as Map<String, dynamic>);
  }

  Future<ItemInfo> adjustStock(int id, double change, String reason, String note) async {
    final r = await ApiClient.I.post('/items/$id/adjust', {'qty_change': change, 'reason': reason, 'note': note});
    return ItemInfo.fromJson(r['item'] as Map<String, dynamic>);
  }

  Future<List<PartyInfo>> suppliers() async {
    final r = await ApiClient.I.get('/parties');
    return [
      for (final j in (r['parties'] as List? ?? const [])) PartyInfo.fromJson(j as Map<String, dynamic>),
    ].where((p) => p.isSupplier).toList();
  }

  Future<PartyInfo> addSupplier({required String name, String phone = '', String gstin = '', String state = ''}) async {
    final r = await ApiClient.I.post('/parties', {
      'name': name,
      'phone': phone,
      'type': 'supplier',
      'gst_registered': gstin.isNotEmpty,
      'gstin': gstin,
      'state': state,
    });
    return PartyInfo.fromJson(r['party'] as Map<String, dynamic>);
  }
}
