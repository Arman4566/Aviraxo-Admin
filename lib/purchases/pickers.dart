import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/lookup_repo.dart';
import '../data/models.dart';

/// Search and choose a stock item. Returns null if dismissed.
Future<ItemInfo?> pickItem(BuildContext context) {
  return showModalBottomSheet<ItemInfo>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _ItemPicker(),
  );
}

class _ItemPicker extends StatefulWidget {
  const _ItemPicker();

  @override
  State<_ItemPicker> createState() => _ItemPickerState();
}

class _ItemPickerState extends State<_ItemPicker> {
  List<ItemInfo>? _items;
  String? _error;
  String _q = '';

  @override
  void initState() {
    super.initState();
    LookupRepo().items().then((v) {
      if (mounted) setState(() => _items = v);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = '$e');
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = _items;
    final shown = all == null ? <ItemInfo>[] : all.where((i) => i.name.toLowerCase().contains(_q.toLowerCase()) || i.sku.toLowerCase().contains(_q.toLowerCase())).toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search items', border: OutlineInputBorder()),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            Expanded(
              child: _error != null
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
                  : all == null
                      ? const Center(child: CircularProgressIndicator())
                      : shown.isEmpty
                          ? const Center(child: Text('No items found'))
                          : ListView.builder(
                              itemCount: shown.length,
                              itemBuilder: (_, i) {
                                final it = shown[i];
                                return ListTile(
                                  title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                                  subtitle: Text('Buy ${inr(it.purchasePrice)}${it.stockEnabled ? ' • Stock ${qtyText(it.stockQty)} ${it.unit}' : ''}'),
                                  onTap: () => Navigator.pop(context, it),
                                );
                              },
                            ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Result of the supplier picker: a chosen supplier, or "no supplier".
class SupplierChoice {
  SupplierChoice(this.supplier);
  final PartyInfo? supplier;
}

Future<SupplierChoice?> pickSupplier(BuildContext context) {
  return showModalBottomSheet<SupplierChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _SupplierPicker(),
  );
}

class _SupplierPicker extends StatefulWidget {
  const _SupplierPicker();

  @override
  State<_SupplierPicker> createState() => _SupplierPickerState();
}

class _SupplierPickerState extends State<_SupplierPicker> {
  final _repo = LookupRepo();
  List<PartyInfo>? _list;
  String? _error;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await _repo.suppliers();
      if (mounted) setState(() => _list = v);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _add() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final gstin = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New supplier'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (optional)')),
            TextField(controller: gstin, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'GSTIN (optional)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    if (name.text.trim().isEmpty) return;
    try {
      final p = await _repo.addSupplier(name: name.text.trim(), phone: phone.text.trim(), gstin: gstin.text.trim().toUpperCase());
      if (mounted) Navigator.pop(context, SupplierChoice(p));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _list;
    final shown = all == null ? <PartyInfo>[] : all.where((p) => p.name.toLowerCase().contains(_q.toLowerCase())).toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search suppliers', border: OutlineInputBorder()),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            ListTile(leading: const Icon(Icons.add_circle_outline), title: const Text('Add new supplier'), onTap: _add),
            ListTile(leading: const Icon(Icons.person_off_outlined), title: const Text('No supplier'), onTap: () => Navigator.pop(context, SupplierChoice(null))),
            const Divider(height: 1),
            Expanded(
              child: _error != null
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
                  : all == null
                      ? const Center(child: CircularProgressIndicator())
                      : shown.isEmpty
                          ? const Center(child: Text('No suppliers yet'))
                          : ListView.builder(
                              itemCount: shown.length,
                              itemBuilder: (_, i) => ListTile(
                                title: Text(shown[i].name, style: const TextStyle(fontWeight: FontWeight.w800)),
                                subtitle: shown[i].phone.isEmpty ? null : Text(shown[i].phone),
                                onTap: () => Navigator.pop(context, SupplierChoice(shown[i])),
                              ),
                            ),
            ),
          ]),
        ),
      ),
    );
  }
}
