import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format.dart';
import '../data/lookup_repo.dart';
import '../data/models.dart';
import '../core/app_theme.dart';

/// Add a new item, or edit one. Stock changes on an existing item go through "Adjust stock" so they are recorded in the stock ledger.
class ItemFormScreen extends StatefulWidget {
  const ItemFormScreen({super.key, this.item});
  final ItemInfo? item;

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final _repo = LookupRepo();
  late final TextEditingController _name, _category, _unit, _hsn, _buy, _sell, _gstRate, _low, _opening, _location;
  late bool _gstOn;
  late bool _stockOn;
  bool _saving = false;
  ItemInfo? _current;

  bool get _isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    _current = i;
    _name = TextEditingController(text: i?.name ?? '');
    _category = TextEditingController(text: i?.category ?? '');
    _unit = TextEditingController(text: i?.unit ?? 'pcs');
    _hsn = TextEditingController(text: i?.hsn ?? '');
    _buy = TextEditingController(text: i == null || i.purchasePrice == 0 ? '' : qtyText(toRupees(i.purchasePrice)));
    _sell = TextEditingController(text: i == null || i.sellingPrice == 0 ? '' : qtyText(toRupees(i.sellingPrice)));
    _gstRate = TextEditingController(text: i == null || i.gstRate == 0 ? '' : qtyText(i.gstRate));
    _low = TextEditingController(text: i == null || i.lowStockLevel == 0 ? '' : '${i.lowStockLevel}');
    _opening = TextEditingController(text: '');
    _location = TextEditingController(text: i?.location ?? '');
    _gstOn = i?.gstEnabled ?? false;
    _stockOn = i?.stockEnabled ?? true;
  }

  @override
  void dispose() {
    for (final c in [_name, _category, _unit, _hsn, _buy, _sell, _gstRate, _low, _opening, _location]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      _toast('Enter the item name.');
      return;
    }
    final gst = double.tryParse(_gstRate.text.trim()) ?? 0;
    if (gst > 100) {
      _toast('GST cannot be more than 100%.');
      return;
    }
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'category': _category.text.trim(),
      'unit': _unit.text.trim().isEmpty ? 'pcs' : _unit.text.trim(),
      'hsn': _hsn.text.trim(),
      'purchase_price': toPaise(double.tryParse(_buy.text.trim()) ?? 0),
      'selling_price': toPaise(double.tryParse(_sell.text.trim()) ?? 0),
      'gst_enabled': _gstOn,
      'gst_rate': gst,
      'stock_enabled': _stockOn,
      'low_stock_level': int.tryParse(_low.text.trim()) ?? 0,
      'location': _location.text.trim(),
      // stock_qty is only sent for a NEW item (opening stock). Sending it on edit would overwrite the live stock.
      if (!_isEdit) 'stock_qty': double.tryParse(_opening.text.trim()) ?? 0,
    };
    setState(() => _saving = true);
    try {
      await _repo.saveItem(widget.item?.id, body);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _toast('$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _adjust() async {
    final qty = TextEditingController();
    final note = TextEditingController();
    String reason = 'correction';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Adjust stock'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Now: ${qtyText(_current!.stockQty)} ${_current!.unit}'),
              TextField(
                controller: qty,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))],
                decoration: const InputDecoration(labelText: 'Change (+ adds, - removes)', hintText: 'e.g. 10 or -3'),
              ),
              DropdownButtonFormField<String>(
                initialValue: reason,
                items: const ['correction', 'damaged', 'stock count', 'sample', 'other'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                onChanged: (v) => setD(() => reason = v ?? 'correction'),
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Note (optional)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final change = double.tryParse(qty.text.trim()) ?? 0;
    if (change == 0) {
      _toast('Enter a quantity other than 0.');
      return;
    }
    try {
      final updated = await _repo.adjustStock(_current!.id, change, reason, note.text.trim());
      if (mounted) {
        setState(() => _current = updated);
        _toast('Stock updated: ${qtyText(updated.stockQty)} ${updated.unit}');
      }
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  static final _numFmt = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
  static const _dec = TextInputType.numberWithOptions(decimal: true);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(title: Text(_isEdit ? 'Edit item' : 'Add item')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.line)),
            child: Column(children: [
              TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Item name')),
              TextField(controller: _category, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Category (optional)')),
              Row(children: [
                Expanded(child: TextField(controller: _unit, decoration: const InputDecoration(labelText: 'Unit'))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _hsn, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'HSN (optional)'))),
              ]),
              Row(children: [
                Expanded(child: TextField(controller: _buy, keyboardType: _dec, inputFormatters: _numFmt, decoration: const InputDecoration(labelText: 'Buying price', prefixText: '₹ '))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _sell, keyboardType: _dec, inputFormatters: _numFmt, decoration: const InputDecoration(labelText: 'Selling price', prefixText: '₹ '))),
              ]),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('GST applies'), value: _gstOn, onChanged: (v) => setState(() => _gstOn = v)),
              if (_gstOn) TextField(controller: _gstRate, keyboardType: _dec, inputFormatters: _numFmt, decoration: const InputDecoration(labelText: 'GST rate', suffixText: '%')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Track stock'), value: _stockOn, onChanged: (v) => setState(() => _stockOn = v)),
              if (_stockOn) ...[
                if (!_isEdit)
                  TextField(controller: _opening, keyboardType: _dec, inputFormatters: _numFmt, decoration: const InputDecoration(labelText: 'Opening stock')),
                TextField(controller: _low, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Low stock alert level')),
                TextField(controller: _location, decoration: const InputDecoration(labelText: 'Location / shelf (optional)')),
              ],
            ]),
          ),
          if (_isEdit && _stockOn && _current != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.line)),
              child: Row(children: [
                Expanded(child: Text('In stock: ${qtyText(_current!.stockQty)} ${_current!.unit}', style: const TextStyle(fontWeight: FontWeight.w900))),
                OutlinedButton(onPressed: _adjust, child: const Text('Adjust stock')),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving...' : 'Save', style: const TextStyle(fontWeight: FontWeight.w900))),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
