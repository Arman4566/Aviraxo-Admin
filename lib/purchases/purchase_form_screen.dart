import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../data/purchase_repo.dart';
import 'pickers.dart';
import '../core/app_theme.dart';

/// Add a new supplier bill, or edit an existing one ([existing]). Saves through the Aviraxo server, which also moves the stock.
class PurchaseFormScreen extends StatefulWidget {
  const PurchaseFormScreen({super.key, this.existing});
  final Purchase? existing;

  @override
  State<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
}

class _PurchaseFormScreenState extends State<PurchaseFormScreen> {
  final _repo = PurchaseRepo();
  late final TextEditingController _billNo;
  late final TextEditingController _notes;
  late final TextEditingController _paid;
  late DateTime _date;
  int? _supplierId;
  String _supplierName = '';
  bool _gst = false;
  bool _updatePrices = true;
  bool _saving = false;
  late List<PurchaseLine> _lines;

  bool get _isEdit => widget.existing != null;
  bool get _firmHasGst => Session.I.current?.gstRegistered == true;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _billNo = TextEditingController(text: e?.billNo ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _paid = TextEditingController(text: '');
    _date = e?.billDate ?? DateTime.now();
    _supplierId = e?.supplierId;
    _supplierName = e?.supplierName ?? '';
    _gst = e?.gstEnabled ?? false;
    _lines = [for (final l in (e?.lines ?? <PurchaseLine>[])) l.copy()];
  }

  @override
  void dispose() {
    _billNo.dispose();
    _notes.dispose();
    _paid.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  double get _estimate => _lines.fold<double>(0, (s, l) => s + l.estimateFor(_gst));

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickSupplier() async {
    final c = await pickSupplier(context);
    if (c == null) return;
    setState(() {
      _supplierId = c.supplier?.id;
      _supplierName = c.supplier?.name ?? '';
    });
  }

  Future<void> _editLine(int? index) async {
    final line = await showModalBottomSheet<PurchaseLine>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LineEditor(initial: index == null ? null : _lines[index], showGst: _gst),
    );
    if (line == null) return;
    setState(() {
      if (index == null) {
        _lines.add(line);
      } else {
        _lines[index] = line;
      }
    });
  }

  Future<void> _save() async {
    if (_billNo.text.trim().isEmpty) {
      _toast('Enter the supplier bill number.');
      return;
    }
    if (_lines.isEmpty) {
      _toast('Add at least one item.');
      return;
    }
    final paid = double.tryParse(_paid.text.trim()) ?? 0;
    if (paid < 0) {
      _toast('Amount paid cannot be negative.');
      return;
    }
    setState(() => _saving = true);
    try {
      final Purchase saved;
      if (_isEdit) {
        saved = await _repo.update(
          widget.existing!.id,
          billNo: _billNo.text,
          billDate: _date,
          supplierId: _supplierId,
          supplierName: _supplierName,
          gst: _gst,
          notes: _notes.text,
          lines: _lines,
        );
      } else {
        saved = await _repo.create(
          billNo: _billNo.text,
          billDate: _date,
          supplierId: _supplierId,
          supplierName: _supplierName,
          gst: _gst,
          notes: _notes.text,
          paid: paid,
          lines: _lines,
          updatePrices: _updatePrices,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, saved);
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _card(Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.line)),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(title: Text(_isEdit ? 'Edit purchase' : 'Add purchase')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _card(Column(children: [
            TextField(
              controller: _billNo,
              decoration: const InputDecoration(labelText: 'Supplier bill number', prefixIcon: Icon(Icons.receipt_long_outlined)),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Bill date'),
              subtitle: Text(dmy(_date)),
              onTap: _pickDate,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.store_outlined),
              title: const Text('Supplier'),
              subtitle: Text(_supplierName.isEmpty ? 'Tap to choose' : _supplierName),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickSupplier,
            ),
            if (_firmHasGst)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bill has GST'),
                value: _gst,
                onChanged: (v) => setState(() => _gst = v),
              ),
          ])),
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text('Items', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
              TextButton.icon(onPressed: () => _editLine(null), icon: const Icon(Icons.add), label: const Text('Add item')),
            ]),
            if (_lines.isEmpty) Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No items yet.', style: TextStyle(color: context.muted))),
            for (var i = 0; i < _lines.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => _editLine(i),
                title: Text(_lines[i].name, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('${qtyText(_lines[i].qty)} ${_lines[i].unit} × ${rupees(_lines[i].rate)}'
                    '${_lines[i].discountValue > 0 ? ' • disc ${_lines[i].discountIsPercent ? '${qtyText(_lines[i].discountValue)}%' : rupees(_lines[i].discountValue)}' : ''}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(rupees(_lines[i].estimateFor(_gst)), style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => setState(() => _lines.removeAt(i))),
                ]),
              ),
            const Divider(),
            Row(children: [
              const Expanded(child: Text('Approx. total', style: TextStyle(fontWeight: FontWeight.w800))),
              Text(rupees(_estimate), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ]),
            Text('The server works out the final total (GST, rounding) when you save.', style: TextStyle(fontSize: 11, color: context.muted)),
          ])),
          _card(Column(children: [
            if (!_isEdit) ...[
              TextField(
                controller: _paid,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(labelText: 'Amount paid now (optional)', prefixText: '₹ ', prefixIcon: Icon(Icons.payments_outlined)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Update item purchase prices'),
                subtitle: const Text('Set each item\'s buying price from this bill'),
                value: _updatePrices,
                onChanged: (v) => setState(() => _updatePrices = v),
              ),
            ] else
              Align(
                alignment: Alignment.centerLeft,
                child: Text('To record a payment, use "Pay supplier" on the bill page.', style: TextStyle(color: context.muted, fontSize: 12)),
              ),
            const SizedBox(height: 8),
            TextField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)', prefixIcon: Icon(Icons.notes_outlined))),
          ])),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save purchase', style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Bottom sheet to add or change one line of the bill.
class _LineEditor extends StatefulWidget {
  const _LineEditor({this.initial, required this.showGst});
  final PurchaseLine? initial;
  final bool showGst;

  @override
  State<_LineEditor> createState() => _LineEditorState();
}

class _LineEditorState extends State<_LineEditor> {
  late final TextEditingController _name;
  late final TextEditingController _qty;
  late final TextEditingController _unit;
  late final TextEditingController _rate;
  late final TextEditingController _disc;
  late final TextEditingController _hsn;
  late final TextEditingController _gst;
  int? _itemId;
  bool _pct = true;

  @override
  void initState() {
    super.initState();
    final l = widget.initial;
    _itemId = l?.itemId;
    _name = TextEditingController(text: l?.name ?? '');
    _qty = TextEditingController(text: l == null ? '1' : qtyText(l.qty));
    _unit = TextEditingController(text: l?.unit ?? 'pcs');
    _rate = TextEditingController(text: l == null || l.rate == 0 ? '' : qtyText(l.rate));
    _disc = TextEditingController(text: l == null || l.discountValue == 0 ? '' : qtyText(l.discountValue));
    _hsn = TextEditingController(text: l?.hsn ?? '');
    _gst = TextEditingController(text: l == null || l.gstSlab == 0 ? '' : qtyText(l.gstSlab));
    _pct = l?.discountIsPercent ?? true;
  }

  @override
  void dispose() {
    for (final c in [_name, _qty, _unit, _rate, _disc, _hsn, _gst]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _fromStock() async {
    final it = await pickItem(context);
    if (it == null) return;
    setState(() {
      _itemId = it.id;
      _name.text = it.name;
      _unit.text = it.unit;
      _hsn.text = it.hsn;
      _rate.text = it.purchasePrice == 0 ? '' : qtyText(toRupees(it.purchasePrice));
      _gst.text = it.gstEnabled && it.gstRate > 0 ? qtyText(it.gstRate) : '';
    });
  }

  void _done() {
    final qty = double.tryParse(_qty.text.trim()) ?? 0;
    final rate = double.tryParse(_rate.text.trim()) ?? 0;
    final disc = double.tryParse(_disc.text.trim()) ?? 0;
    final gst = double.tryParse(_gst.text.trim()) ?? 0;
    String? err;
    if (_name.text.trim().isEmpty) {
      err = 'Enter the item name.';
    } else if (qty <= 0) {
      err = 'Quantity must be more than 0.';
    } else if (_pct && disc > 100) {
      err = 'Discount cannot be more than 100%.';
    } else if (gst > 100) {
      err = 'GST cannot be more than 100%.';
    }
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.pop(
      context,
      PurchaseLine(
        itemId: _itemId,
        name: _name.text.trim(),
        unit: _unit.text.trim().isEmpty ? 'pcs' : _unit.text.trim(),
        hsn: _hsn.text.trim(),
        gstSlab: widget.showGst ? gst : 0,
        qty: qty,
        rate: rate,
        discountIsPercent: _pct,
        discountValue: disc,
      ),
    );
  }

  static final _num = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
  static const _dec = TextInputType.numberWithOptions(decimal: true);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OutlinedButton.icon(onPressed: _fromStock, icon: const Icon(Icons.inventory_2_outlined), label: Text(_itemId == null ? 'Pick from stock items' : 'Linked to stock item (tap to change)')),
            const SizedBox(height: 4),
            Text('Linked items add to stock when you save. An item typed by hand does not change stock.', style: TextStyle(fontSize: 11, color: context.muted)),
            TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Item name')),
            Row(children: [
              Expanded(child: TextField(controller: _qty, keyboardType: _dec, inputFormatters: _num, decoration: const InputDecoration(labelText: 'Quantity'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _unit, decoration: const InputDecoration(labelText: 'Unit'))),
            ]),
            TextField(controller: _rate, keyboardType: _dec, inputFormatters: _num, decoration: const InputDecoration(labelText: 'Rate per piece (before GST)', prefixText: '₹ ')),
            Row(children: [
              Expanded(child: TextField(controller: _disc, keyboardType: _dec, inputFormatters: _num, decoration: InputDecoration(labelText: 'Discount', prefixText: _pct ? null : '₹ ', suffixText: _pct ? '%' : null))),
              const SizedBox(width: 12),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: true, label: Text('%')), ButtonSegment(value: false, label: Text('₹'))],
                selected: {_pct},
                onSelectionChanged: (s) => setState(() => _pct = s.first),
              ),
            ]),
            Row(children: [
              Expanded(child: TextField(controller: _hsn, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'HSN (optional)'))),
              if (widget.showGst) ...[
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _gst, keyboardType: _dec, inputFormatters: _num, decoration: const InputDecoration(labelText: 'GST %'))),
              ],
            ]),
            const SizedBox(height: 16),
            FilledButton(onPressed: _done, child: const Text('Done')),
          ]),
        ),
      ),
    );
  }
}
