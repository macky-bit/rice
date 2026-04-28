import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/product.dart';
import '../../models/stock_movement.dart';
import '../../providers/app_providers.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common_widgets.dart';

class SalesScreen extends ConsumerStatefulWidget {
  const SalesScreen({super.key});

  @override
  ConsumerState<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends ConsumerState<SalesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales & POS'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primary,
          tabs: const [
            Tab(text: 'New Sale', icon: Icon(Icons.point_of_sale, size: 20)),
            Tab(text: 'History', icon: Icon(Icons.receipt_long, size: 20)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _POSTab(),
          _SalesHistoryTab(),
        ],
      ),
    );
  }
}

// ─── POS Tab ──────────────────────────────────────────────────────────────────
class _POSTab extends ConsumerStatefulWidget {
  const _POSTab();

  @override
  ConsumerState<_POSTab> createState() => _POSTabState();
}

class _POSTabState extends ConsumerState<_POSTab> {
  final _searchCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: '0');
  String _paymentMethod = 'Cash';
  bool _isProcessing = false;
  double _taxRate = 0;

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final productsAsync = ref.watch(filteredProductsProvider);
    final subtotal = ref.watch(cartSubtotalProvider);
    final discount = double.tryParse(_discountCtrl.text) ?? 0;
    final tax = (subtotal - discount) * (_taxRate / 100);
    final total = subtotal - discount + tax;
    final currency = NumberFormat.currency(symbol: '₱', decimalDigits: 2);

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              // Left: Product Search & Cart
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    // Search
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => ref
                            .read(productSearchQueryProvider.notifier)
                            .state = v,
                        decoration: const InputDecoration(
                          hintText: 'Search products...',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                      ),
                    ),
                    // Product grid
                    Expanded(
                      child: productsAsync.when(
                        loading: () => const AppLoading(),
                        error: (e, _) => Text('$e'),
                        data: (products) {
                          final inStock =
                              products.where((p) => !p.isOutOfStock).toList();
                          if (inStock.isEmpty) {
                            return const EmptyState(
                              icon: Icons.inventory_2_outlined,
                              title: 'No products',
                              subtitle: 'Add products to start selling',
                            );
                          }
                          return GridView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              childAspectRatio: 1.4,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                            ),
                            itemCount: inStock.length,
                            itemBuilder: (ctx, i) =>
                                _ProductCard(product: inStock[i]),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Right: Cart
              Container(
                width: 280,
                decoration: const BoxDecoration(
                  border: Border(
                      left: BorderSide(color: AppTheme.divider)),
                ),
                child: Column(
                  children: [
                    // Cart header
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        border: Border(
                            bottom: BorderSide(color: AppTheme.divider)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.shopping_cart_outlined,
                              color: AppTheme.primary),
                          const SizedBox(width: 8),
                          const Text('Cart',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 16)),
                          const Spacer(),
                          if (cart.isNotEmpty)
                            TextButton(
                              onPressed: () => ref
                                  .read(cartProvider.notifier)
                                  .clearCart(),
                              child: const Text('Clear',
                                  style: TextStyle(color: AppTheme.danger)),
                            ),
                        ],
                      ),
                    ),

                    // Cart items
                    Expanded(
                      child: cart.isEmpty
                          ? const Center(
                              child: Text('Cart is empty',
                                  style: TextStyle(
                                      color: AppTheme.textSecondary)),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(8),
                              itemCount: cart.length,
                              itemBuilder: (ctx, i) {
                                final item = cart[i];
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.productName,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            // Qty stepper
                                            _QtyStepper(
                                              qty: item.quantity,
                                              onChanged: (q) => ref
                                                  .read(cartProvider.notifier)
                                                  .updateQuantity(
                                                      item.productId, q),
                                            ),
                                            const Spacer(),
                                            Text(
                                              currency.format(item.total),
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.primary),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),

                    // Summary & checkout
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        border: Border(
                            top: BorderSide(color: AppTheme.divider)),
                      ),
                      child: Column(
                        children: [
                          _SummaryRow('Subtotal', currency.format(subtotal)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Text('Discount (₱)',
                                  style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 13)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _discountCtrl,
                                  decoration: const InputDecoration(isDense: true),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d*\.?\d*'))
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  textAlign: TextAlign.right,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          _SummaryRow('Tax', currency.format(tax)),
                          const Divider(),
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('TOTAL',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15)),
                              Text(
                                currency.format(total),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Payment method
                          DropdownButtonFormField<String>(
                            value: _paymentMethod,
                            decoration: const InputDecoration(
                              labelText: 'Payment',
                              isDense: true,
                            ),
                            items: ['Cash', 'Card', 'GCash', 'Maya']
                                .map((m) => DropdownMenuItem(
                                    value: m, child: Text(m)))
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _paymentMethod = v!),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed:
                                  cart.isEmpty || _isProcessing
                                      ? null
                                      : () => _checkout(total, discount),
                              child: _isProcessing
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          color: Colors.white, strokeWidth: 2))
                                  : const Text('Process Sale'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _checkout(double total, double discount) async {
    setState(() => _isProcessing = true);
    try {
      final cart = ref.read(cartProvider);
      final sale = await ref.read(firebaseServiceProvider).processSale(
            items: cart,
            discount: discount,
            taxRate: _taxRate,
            paymentMethod: _paymentMethod,
          );

      ref.read(cartProvider.notifier).clearCart();
      _discountCtrl.text = '0';

      if (mounted) {
        _showReceiptDialog(sale.receiptNumber, total);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('$e'),
              backgroundColor: AppTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showReceiptDialog(String receiptNumber, double total) {
    final currency =
        NumberFormat.currency(symbol: '₱', decimalDigits: 2);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: AppTheme.secondary),
            SizedBox(width: 8),
            Text('Sale Complete!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Receipt: $receiptNumber'),
            const SizedBox(height: 8),
            Text(
              currency.format(total),
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('New Sale'),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends ConsumerWidget {
  final Product product;

  const _ProductCard({required this.product});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency =
        NumberFormat.currency(symbol: '₱', decimalDigits: 2);
    return InkWell(
      onTap: () {
        ref.read(cartProvider.notifier).addItem(product, 1);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${product.name} added to cart'),
            duration: const Duration(seconds: 1),
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.divider),
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  product.name[0].toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              product.name,
              style: const TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              currency.format(product.sellingPrice),
              style: const TextStyle(
                  color: AppTheme.primary, fontWeight: FontWeight.w700),
            ),
            Text(
              '${product.currentStock} left',
              style: TextStyle(
                fontSize: 11,
                color: product.isLowStock
                    ? AppTheme.danger
                    : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  final int qty;
  final ValueChanged<int> onChanged;

  const _QtyStepper({required this.qty, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StepBtn(
          icon: Icons.remove,
          onPressed: () => onChanged(qty - 1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('$qty',
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        _StepBtn(
          icon: Icons.add,
          onPressed: () => onChanged(qty + 1),
        ),
      ],
    );
  }
}

class _StepBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _StepBtn({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 26,
      height: 26,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 14),
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor: AppTheme.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          side: const BorderSide(color: AppTheme.divider),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(
                color: AppTheme.textSecondary, fontSize: 13)),
        Text(value,
            style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

// ─── Sales History Tab ────────────────────────────────────────────────────────
class _SalesHistoryTab extends ConsumerWidget {
  const _SalesHistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salesAsync = ref.watch(salesStreamProvider);
    final currency = NumberFormat.currency(symbol: '₱', decimalDigits: 2);
    final dateFormat = DateFormat('MMM d, y · h:mm a');

    return salesAsync.when(
      loading: () => const AppLoading(),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (sales) {
        if (sales.isEmpty) {
          return const EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No sales yet',
            subtitle: 'Processed sales will appear here',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: sales.length,
          itemBuilder: (ctx, i) {
            final sale = sales[i];
            return Card(
              child: ExpansionTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.receipt_outlined,
                      color: AppTheme.secondary, size: 20),
                ),
                title: Text(
                  sale.receiptNumber,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(dateFormat.format(sale.timestamp)),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      currency.format(sale.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      sale.paymentMethod,
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
                children: [
                  ...sale.items.map((item) => ListTile(
                        dense: true,
                        title: Text(item.productName),
                        subtitle: Text('${item.quantity} × ${currency.format(item.unitPrice)}'),
                        trailing: Text(currency.format(item.total),
                            style: const TextStyle(
                                fontWeight: FontWeight.w600)),
                      )),
                  const Divider(height: 1),
                  ListTile(
                    dense: true,
                    title: const Text('Discount'),
                    trailing: Text('- ${currency.format(sale.discount)}'),
                  ),
                  ListTile(
                    dense: true,
                    title: const Text('Tax'),
                    trailing: Text(currency.format(sale.tax)),
                  ),
                  ListTile(
                    title: const Text('Total',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    trailing: Text(
                      currency.format(sale.total),
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary,
                          fontSize: 16),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}