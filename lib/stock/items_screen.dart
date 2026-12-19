import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/lookup_repo.dart';
import '../data/models.dart';
import 'item_form_screen.dart';
import '../core/app_theme.dart';

/// Stock list: every item with its live stock, same data as the Aviraxo app's inventory.
class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key});

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  final _repo = LookupRepo();
  List<ItemInfo>? _items;
  String? _error;
  bool _loading = true;
  bool _lowOnly = false;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final v = await _repo.items();
      if (mounted) setState(() => _items = v);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open([ItemInfo? item]) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ItemFormScreen(item: item)));
    if (changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final all = _items;
    final shown = all == null
        ? <ItemInfo>[]
        : all.where((i) {
            if (_lowOnly && !(i.isLow || i.isOut)) return false;
            final q = _q.toLowerCase();
            return q.isEmpty || i.name.toLowerCase().contains(q) || i.sku.toLowerCase().contains(q) || i.category.toLowerCase().contains(q);
          }).toList();
    return Scaffold(
      backgroundColor: context.pageBg,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _open(), icon: const Icon(Icons.add), label: const Text('Add item')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search items', filled: true, fillColor: context.cardBg, border: const OutlineInputBorder()),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(label: const Text('Low / out of stock'), selected: _lowOnly, onSelected: (v) => setState(() => _lowOnly = v)),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _loading && all == null
                ? ListView(children: const [Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))])
                : _error != null && all == null
                    ? ListView(children: [
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            OutlinedButton(onPressed: _load, child: const Text('Try again')),
                          ]),
                        ),
                      ])
                    : shown.isEmpty
                        ? ListView(children: const [Padding(padding: EdgeInsets.all(40), child: Center(child: Text('No items')))])
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                            itemCount: shown.length,
                            itemBuilder: (_, i) {
                              final it = shown[i];
                              final color = it.isOut ? Colors.red : (it.isLow ? Colors.orange : Colors.green);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                elevation: 0,
                                color: context.cardBg,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: context.line)),
                                child: ListTile(
                                  onTap: () => _open(it),
                                  title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
                                  subtitle: Text('Buy ${inr(it.purchasePrice)} • Sell ${inr(it.sellingPrice)}${it.category.isEmpty ? '' : ' • ${it.category}'}'),
                                  trailing: it.stockEnabled
                                      ? Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                          Text(qtyText(it.stockQty), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: color)),
                                          Text(it.unit, style: TextStyle(fontSize: 11, color: context.muted)),
                                        ])
                                      : Text('no stock\ntracking', textAlign: TextAlign.end, style: TextStyle(fontSize: 11, color: context.muted)),
                                ),
                              );
                            },
                          ),
          ),
        ),
      ]),
    );
  }
}
