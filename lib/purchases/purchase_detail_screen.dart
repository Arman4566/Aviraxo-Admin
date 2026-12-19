import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/purchase_repo.dart';
import 'purchase_form_screen.dart';
import '../core/app_theme.dart';

/// One purchase bill: lines, totals, history, and the actions Edit / Record payment / Cancel.
class PurchaseDetailScreen extends StatefulWidget {
  const PurchaseDetailScreen({super.key, required this.purchaseId});
  final int purchaseId;

  @override
  State<PurchaseDetailScreen> createState() => _PurchaseDetailScreenState();
}

class _PurchaseDetailScreenState extends State<PurchaseDetailScreen> {
  final _repo = PurchaseRepo();
  Purchase? _p;
  String? _error;
  bool _busy = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = await _repo.get(widget.purchaseId);
      if (mounted) setState(() => _p = p);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _run(Future<Purchase> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      final p = await action();
      _changed = true;
      if (mounted) {
        setState(() => _p = p);
        _toast(done);
      }
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final p = _p!;
    final saved = await Navigator.push<Purchase>(context, MaterialPageRoute(builder: (_) => PurchaseFormScreen(existing: p)));
    if (saved != null) {
      _changed = true;
      setState(() => _p = saved);
      _toast('Purchase updated');
    }
  }

  Future<void> _pay() async {
    final p = _p!;
    final c = TextEditingController(text: p.balanceDue.toStringAsFixed(2));
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Payment to supplier'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Amount (due ${rupees(p.balanceDue)})', prefixText: '₹ '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())), child: const Text('Save')),
        ],
      ),
    );
    if (amount == null || amount <= 0) return;
    await _run(() => _repo.pay(p.id, amount), 'Payment recorded');
  }

  Future<void> _cancel() async {
    final p = _p!;
    final c = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this purchase?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('The stock it added will be taken out again. This cannot be undone.', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 8),
            TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'Reason (at least 3 letters)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Keep it')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Cancel purchase'),
          ),
        ],
      ),
    );
    if (reason == null) return;
    if (reason.length < 3) {
      _toast('Enter a reason of at least 3 letters.');
      return;
    }
    await _run(() => _repo.cancel(p.id, reason), 'Purchase cancelled');
  }

  Widget _row(String l, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(l, style: TextStyle(color: context.muted))),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w700)),
        ]),
      );

  Widget _box(List<Widget> children) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        backgroundColor: context.pageBg,
        appBar: AppBar(title: Text(p == null ? 'Purchase' : 'Bill ${p.billNo}')),
        body: p == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(onPressed: _load, child: const Text('Try again')),
                        ]),
                      ),
              )
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (p.isCancelled)
                    _box([
                      const Text('CANCELLED', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w900)),
                      if (p.cancelReason.isNotEmpty) Text(p.cancelReason),
                    ]),
                  _box([
                    Text(p.supplierName.isEmpty ? 'No supplier' : p.supplierName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                    if (p.supplierPhone.isNotEmpty) Text(p.supplierPhone),
                    if (p.supplierGstin.isNotEmpty) Text('GSTIN ${p.supplierGstin}'),
                    const SizedBox(height: 6),
                    _row('Bill date', dmy(p.billDate)),
                    _row('Status', p.isCancelled ? 'cancelled' : p.paymentStatus),
                    if (p.notes.isNotEmpty) _row('Notes', p.notes),
                  ]),
                  _box([
                    const Text('Items', style: TextStyle(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    for (final l in p.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(l.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('${qtyText(l.qty)} ${l.unit} × ${rupees(l.rate)}', style: TextStyle(color: context.muted, fontSize: 12)),
                            ]),
                          ),
                          Text(rupees(l.lineTotal), style: const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      ),
                  ]),
                  _box([
                    _row('Subtotal', rupees(p.subtotal)),
                    if (p.discountTotal > 0) _row('Discount', '- ${rupees(p.discountTotal)}'),
                    if (p.gstEnabled) ...[
                      if (p.isInterstate) _row('IGST', rupees(p.igst)) else ...[_row('CGST', rupees(p.cgst)), _row('SGST', rupees(p.sgst))],
                    ],
                    const Divider(),
                    _row('Total', rupees(p.grandTotal), bold: true),
                    _row('Paid', rupees(p.amountPaid)),
                    _row('Still to pay', rupees(p.balanceDue), bold: true),
                  ]),
                  if (p.history.isNotEmpty)
                    _box([
                      const Text('History', style: TextStyle(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 6),
                      for (final h in p.history)
                        Text('${h.action} • ${h.by.isEmpty ? 'system' : h.by} • ${dmy(h.at)} ${h.at.hour.toString().padLeft(2, '0')}:${h.at.minute.toString().padLeft(2, '0')}',
                            style: TextStyle(fontSize: 12, color: context.muted)),
                    ]),
                  if (!p.isCancelled) ...[
                    Row(children: [
                      Expanded(child: FilledButton.icon(onPressed: _busy ? null : _edit, icon: const Icon(Icons.edit_outlined), label: const Text('Edit'))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: (_busy || p.balanceDue <= 0) ? null : _pay,
                          icon: const Icon(Icons.payments_outlined),
                          label: const Text('Pay supplier'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _busy ? null : _cancel,
                      icon: const Icon(Icons.cancel_outlined, color: Colors.red),
                      label: const Text('Cancel purchase', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                  if (_busy) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
                ],
              ),
      ),
    );
  }
}
