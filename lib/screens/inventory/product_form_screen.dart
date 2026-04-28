import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../models/product.dart';
import '../../providers/app_providers.dart';
import '../../utils/app_theme.dart';

class ProductFormScreen extends ConsumerStatefulWidget {
  final Product? product;

  const ProductFormScreen({super.key, this.product});

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _sellCtrl = TextEditingController();
  final _stockCtrl = TextEditingController();
  final _minStockCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();

  String _selectedCategory = 'Other';
  bool _isLoading = false;

  final _categories = [
    'Electronics', 'Clothing', 'Food & Beverage',
    'Hardware', 'Office Supplies', 'Other',
  ];
  final _units = ['pcs', 'kg', 'g', 'liters', 'ml', 'box', 'pack', 'pair'];

  bool get isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      final p = widget.product!;
      _nameCtrl.text = p.name;
      _skuCtrl.text = p.sku;
      _descCtrl.text = p.description ?? '';
      _costCtrl.text = p.costPrice.toString();
      _sellCtrl.text = p.sellingPrice.toString();
      _stockCtrl.text = p.currentStock.toString();
      _minStockCtrl.text = p.minStockLevel.toString();
      _unitCtrl.text = p.unit;
      _selectedCategory = p.category;
    } else {
      _skuCtrl.text = 'SKU-${const Uuid().v4().substring(0, 6).toUpperCase()}';
      _unitCtrl.text = 'pcs';
      _minStockCtrl.text = '5';
      _stockCtrl.text = '0';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _descCtrl.dispose();
    _costCtrl.dispose();
    _sellCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _unitCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final now = DateTime.now();
      final product = Product(
        id: widget.product?.id ?? '',
        name: _nameCtrl.text.trim(),
        sku: _skuCtrl.text.trim(),
        category: _selectedCategory,
        costPrice: double.parse(_costCtrl.text),
        sellingPrice: double.parse(_sellCtrl.text),
        currentStock: int.parse(_stockCtrl.text),
        minStockLevel: int.parse(_minStockCtrl.text),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        unit: _unitCtrl.text.trim(),
        createdAt: widget.product?.createdAt ?? now,
        updatedAt: now,
      );

      final service = ref.read(firebaseServiceProvider);
      if (isEditing) {
        await service.updateProduct(product);
      } else {
        await service.addProduct(product);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Product' : 'Add Product'),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _save,
            child: _isLoading
                ? const SizedBox(
                    width: 20, height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionLabel('Basic Info'),
            _field(
              controller: _nameCtrl,
              label: 'Product Name',
              hint: 'e.g. Wireless Mouse',
              icon: Icons.inventory_outlined,
              validator: (v) =>
                  v == null || v.isEmpty ? 'Name is required' : null,
            ),
            const SizedBox(height: 12),
            _field(
              controller: _skuCtrl,
              label: 'SKU',
              hint: 'e.g. SKU-001',
              icon: Icons.qr_code,
              validator: (v) =>
                  v == null || v.isEmpty ? 'SKU is required' : null,
            ),
            const SizedBox(height: 12),
            // Category dropdown
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Category',
                prefixIcon: Icon(Icons.label_outline),
              ),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedCategory = v!),
            ),
            const SizedBox(height: 12),
            _field(
              controller: _descCtrl,
              label: 'Description (optional)',
              hint: 'Brief product description',
              icon: Icons.notes,
              maxLines: 2,
            ),

            const SizedBox(height: 20),
            _sectionLabel('Pricing'),
            Row(
              children: [
                Expanded(
                  child: _field(
                    controller: _costCtrl,
                    label: 'Cost Price (₱)',
                    hint: '0.00',
                    icon: Icons.money_outlined,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Required';
                      if (double.tryParse(v) == null) return 'Invalid';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field(
                    controller: _sellCtrl,
                    label: 'Selling Price (₱)',
                    hint: '0.00',
                    icon: Icons.sell_outlined,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Required';
                      if (double.tryParse(v) == null) return 'Invalid';
                      return null;
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            _sectionLabel('Stock'),
            Row(
              children: [
                Expanded(
                  child: _field(
                    controller: _stockCtrl,
                    label: 'Initial Stock',
                    hint: '0',
                    icon: Icons.warehouse_outlined,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Required';
                      if (int.tryParse(v) == null) return 'Invalid';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field(
                    controller: _minStockCtrl,
                    label: 'Min Stock Level',
                    hint: '5',
                    icon: Icons.warning_amber_outlined,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Required';
                      if (int.tryParse(v) == null) return 'Invalid';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _units.contains(_unitCtrl.text) ? _unitCtrl.text : null,
              decoration: const InputDecoration(
                labelText: 'Unit',
                prefixIcon: Icon(Icons.straighten),
              ),
              items: _units
                  .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                  .toList(),
              onChanged: (v) => _unitCtrl.text = v ?? 'pcs',
              validator: (v) => v == null ? 'Select a unit' : null,
            ),

            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isLoading ? null : _save,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                  : Text(isEditing ? 'Save Changes' : 'Add Product',
                      style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.primary,
            letterSpacing: 0.5,
          ),
        ),
      );

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon != null ? Icon(icon, size: 20) : null,
      ),
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
    );
  }
}