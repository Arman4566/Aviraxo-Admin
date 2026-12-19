import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/purchase_repo.dart';
import 'purchase_detail_screen.dart';
import 'purchase_form_screen.dart';
import '../core/app_theme.dart';

/// Supplier bills for a period, with totals. Same data as the Purchases screen of the Aviraxo app.
class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final _repo = PurchaseRepo();
  late DateTime _from = DateTime(DateTime.now().year, DateTime.now().month, 1);
  late DateTime _to = DateTime.now();
  bool _showCancelled = false;
  PurchaseList? _data;
  String? _error;
  bool _loading = true;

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
      final d = await _repo.list(from: _from, to: _to, includeCancelled: _showCancelled);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick(bool from) async {
    final d = await showDatePicker(
      context: context,
      initialDate: from ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    if (from) {
      _from = d;
      if (_from.isAfter(_to)) _to = _from;
    } else {
      _to = d;
      if (_from.isAfter(_to)) _from = _to;
    }
    await _load();
  }

  Future<void> _add() async {
    final p = await Navigator.push<Purchase>(context, MaterialPageRoute(builder: (_) => const PurchaseFormScreen()));
    if (p != null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Purchase saved')));
      await _load();
    }
  }

  Widget _stat(String label, double v) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.line)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: context.muted, fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 4),
            Text(rupees(v), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          ],
        ),
      );

  Color _statusColor(Purchase p) {
    if (p.isCancelled) return Colors.grey;
    switch (p.paymentStatus) {
      case 'paid':
        return Colors.green;
      case 'partial':
        return Colors.orange;
      default:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      backgroundColor: context.pageBg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Add purchase'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          children: [
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => _pick(true), child: Text('From ${dmy(_from)}'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () => _pick(false), child: Text('To ${dmy(_to)}'))),
            ]),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Show cancelled bills'),
              value: _showCancelled,
              onChanged: (v) {
                setState(() => _showCancelled = v);
                _load();
              },
            ),
            if (_loading && data == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null && data == null)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: const Text('Try again')),
                ]),
              )
            else if (data != null) ...[
              if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
              Row(children: [
                Expanded(child: _stat('Total purchased', data.total)),
                const SizedBox(width: 10),
                Expanded(child: _stat('Still to pay', data.payable)),
              ]),
              const SizedBox(height: 12),
              if (data.purchases.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.line)),
                  child: const Text('No purchase bills in this period. Tap "Add purchase" to record stock bought from a supplier.'),
                ),
              for (final p in data.purchases)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  elevation: 0,
                  color: context.cardBg,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: context.line)),
                  child: ListTile(
                    onTap: () async {
                      final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => PurchaseDetailScreen(purchaseId: p.id)));
                      if (changed == true) await _load();
                    },
                    title: Text(
                      p.supplierName.isEmpty ? 'Bill ${p.billNo}' : p.supplierName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w800, decoration: p.isCancelled ? TextDecoration.lineThrough : null),
                    ),
                    subtitle: Text('Bill ${p.billNo} • ${dmy(p.billDate)}\n${p.isCancelled ? 'cancelled' : p.paymentStatus}', style: TextStyle(color: _statusColor(p), fontWeight: FontWeight.w700)),
                    isThreeLine: true,
                    trailing: Text(rupees(p.grandTotal), style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
