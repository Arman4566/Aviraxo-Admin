import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../data/admin_repo.dart';
import 'product_form_screen.dart';
import '../core/app_theme.dart';

class ProductsScreen extends StatelessWidget {
  final AdminRepo repo;
  const ProductsScreen({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: repo.watchProducts(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];

        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text("Could not load products: ${snap.error}", textAlign: TextAlign.center),
            ),
          );
        }

        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        return Scaffold(
          backgroundColor: context.pageBg,
          floatingActionButton: FloatingActionButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ProductFormScreen(repo: repo)),
            ),
            child: const Icon(Icons.add),
          ),
          body: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final d = docs[i];
              final data = d.data();
              final active = (data['isActive'] ?? true) == true;

              final name = (data['name'] ?? '').toString();
              final cat = (data['category'] ?? 'Other').toString();
              final price = (data['price'] ?? 0).toString();

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.line),
                  boxShadow: const [
                    BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 6)),
                  ],
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Chip(text: "₹ $price"),
                        _Chip(text: cat),
                        _Chip(
                          text: active ? "Active" : "Inactive",
                          color: active ? Colors.green.shade50 : Colors.red.shade50,
                          textColor: active ? Colors.green.shade800 : Colors.red.shade800,
                        ),
                      ],
                    ),
                  ),
                  trailing: Switch(
                    value: active,
                    onChanged: (v) async {
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await repo.toggleProductActive(d.id, v);
                      } catch (e) {
                        messenger.showSnackBar(SnackBar(content: Text("Update failed: $e")));
                      }
                    },
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProductFormScreen(
                        repo: repo,
                        productId: d.id,
                        initial: data,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final Color? color;
  final Color? textColor;

  const _Chip({required this.text, this.color, this.textColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color ?? Colors.blueGrey.shade50,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.line),
      ),
      child: Text(
        text,
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: textColor ?? Colors.black87),
      ),
    );
  }
}
