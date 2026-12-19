import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/admin_repo.dart';
import '../core/app_theme.dart';

class ProductFormScreen extends StatefulWidget {
  final AdminRepo repo;
  final String? productId;
  final Map<String, dynamic>? initial;

  const ProductFormScreen({
    super.key,
    required this.repo,
    this.productId,
    this.initial,
  });

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  static const categories = [
    "Electronics",
    "Mobile & Accessories",
    "FMCG / Grocery",
    "Garments & Clothing",
    "Hardware & Tools",
    "Pharmacy / Medical",
    "Agriculture",
    "Stationery",
    "Other",
  ];

  late final TextEditingController name;
  late final TextEditingController desc;
  late final TextEditingController price;
  late final TextEditingController seller;

  String selectedCategory = "Other";
  bool active = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final i = widget.initial ?? {};
    name = TextEditingController(text: (i['name'] ?? '').toString());
    desc = TextEditingController(text: (i['description'] ?? '').toString());
    price = TextEditingController(text: (i['price'] ?? '').toString());
    seller = TextEditingController(text: (i['sellerPhone'] ?? '').toString());

    final initialCat = (i['category'] ?? 'Other').toString();
    selectedCategory = categories.contains(initialCat) ? initialCat : "Other";
    active = (i['isActive'] ?? true) == true;
  }

  @override
  void dispose() {
    name.dispose();
    desc.dispose();
    price.dispose();
    seller.dispose();
    super.dispose();
  }

  double _parsePrice(String s) => double.tryParse(s.trim()) ?? 0;

  String _onlyDigits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

  bool _isValidPhone10(String s) => RegExp(r'^\d{10}$').hasMatch(_onlyDigits(s));

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.productId != null;

    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        title: Text(isEdit ? "Edit Product" : "Add Product"),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Card(
            child: Column(
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: "Product name",
                    prefixIcon: Icon(Icons.inventory_2_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(
                    labelText: "Description",
                    prefixIcon: Icon(Icons.notes_outlined),
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 10),

                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  items: categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => selectedCategory = v ?? "Other"),
                  decoration: const InputDecoration(
                    labelText: "Category",
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                ),

                const SizedBox(height: 10),
                TextField(
                  controller: price,
                  decoration: const InputDecoration(
                    labelText: "Price",
                    prefixIcon: Icon(Icons.currency_rupee_rounded),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    // Digits with up to 2 decimals; other input is ignored.
                    TextInputFormatter.withFunction(
                      (oldValue, newValue) =>
                          RegExp(r'^\d*\.?\d{0,2}$').hasMatch(newValue.text) ? newValue : oldValue,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: seller,
                  decoration: const InputDecoration(
                    labelText: "Seller phone (10 digits)",
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          _Card(
            child: SwitchListTile(
              value: active,
              onChanged: (v) => setState(() => active = v),
              title: const Text("Active", style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                if (name.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Enter product name")),
                  );
                  return;
                }
                if (_parsePrice(price.text) <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Enter a price above 0")),
                  );
                  return;
                }
                if (!_isValidPhone10(seller.text.trim())) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Enter valid 10-digit seller phone")),
                  );
                  return;
                }

                setState(() => saving = true);
                try {
                  await widget.repo.upsertProduct(
                    id: widget.productId,
                    name: name.text.trim(),
                    description: desc.text.trim(),
                    category: selectedCategory,
                    price: _parsePrice(price.text),
                    sellerPhone: _onlyDigits(seller.text.trim()),
                    isActive: active,
                  );
                  if (!context.mounted) return;
                  Navigator.pop(context);
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("$e")));
                  setState(() => saving = false);
                }
              },
              child: Text(
                saving ? "Saving..." : "Save",
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.line),
        boxShadow: const [
          BoxShadow(color: Color(0x0D000000), blurRadius: 12, offset: Offset(0, 6)),
        ],
      ),
      child: child,
    );
  }
}
