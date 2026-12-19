import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../data/admin_repo.dart';
import '../core/app_theme.dart';

class OrdersScreen extends StatelessWidget {
  final AdminRepo repo;
  const OrdersScreen({super.key, required this.repo});

  Color _statusColor(String s) {
    switch (s) {
      case 'confirmed':
        return Colors.blue;
      case 'packed':
        return Colors.orange;
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _itemsText(dynamic linesRaw) {
    if (linesRaw is! List) return "";
    final names = <String>[];
    for (final x in linesRaw) {
      if (x is Map) {
        final n = (x['name'] ?? '').toString().trim();
        final q = (x['qty'] ?? '').toString().trim();
        if (n.isNotEmpty) names.add("$n x$q");
      }
    }
    return names.join(", ");
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: repo.watchOrders(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];

        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text("Could not load orders: ${snap.error}", textAlign: TextAlign.center),
            ),
          );
        }

        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (docs.isEmpty) {
          return const Center(child: Text("No orders yet", style: TextStyle(fontWeight: FontWeight.w900)));
        }

        return Scaffold(
          backgroundColor: context.pageBg,
          body: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final d = docs[i];
              final data = d.data();

              final status = (data['status'] ?? 'placed').toString();
              final buyer = (data['buyerPhone'] ?? '').toString();
              final address = (data['buyerAddress'] ?? '').toString();
              final total = (data['total'] ?? 0).toString();
              final items = _itemsText(data['lines']);

              final color = _statusColor(status);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.line),
                  boxShadow: const [
                    BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 6)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            "₹ $total",
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: color.withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: color),
                          ),
                        ),
                        const SizedBox(width: 8),
                        PopupMenuButton<String>(
                          onSelected: (v) async {
                            final messenger = ScaffoldMessenger.of(context);
                            try {
                              await repo.updateOrderStatus(d.id, v);
                            } catch (e) {
                              messenger.showSnackBar(SnackBar(content: Text("Update failed: $e")));
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'placed', child: Text('placed')),
                            PopupMenuItem(value: 'confirmed', child: Text('confirmed')),
                            PopupMenuItem(value: 'packed', child: Text('packed')),
                            PopupMenuItem(value: 'delivered', child: Text('delivered')),
                            PopupMenuItem(value: 'cancelled', child: Text('cancelled')),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    if (items.isNotEmpty)
                      Text("Items: $items", style: const TextStyle(fontWeight: FontWeight.w800)),

                    const SizedBox(height: 8),

                    Text("Phone: $buyer", style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),

                    if (address.trim().isNotEmpty)
                      Text(
                        "Address: $address",
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),

                    const SizedBox(height: 10),
                    Text("Order ID: ${d.id}", style: TextStyle(color: context.muted)),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
