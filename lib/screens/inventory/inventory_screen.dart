import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import '../../models/product.dart';
import '../../providers/app_providers.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common_widgets.dart';
import 'product_form_screen.dart';
import 'product_detail_screen.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(filteredProductsProvider);
    final query = ref.watch(productSearchQueryProvider);
    final selectedCategory = ref.watch(selectedCategoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const ProductFormScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Search & Filter Bar ──────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => ref
                        .read(productSearchQueryProvider.notifier)
                        .state = v,
                    decoration: const InputDecoration(
                      hintText: 'Search by name or SKU...',
                      prefixIcon: Icon(Icons.search, color: AppTheme.textSecondary),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _CategoryFilterButton(selectedCategory: selectedCategory),
              ],
            ),
          ),

          // ── Category Chips ───────────────────────────────────────
          if (selectedCategory != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Chip(
                    label: Text(selectedCategory),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () => ref
                        .read(selectedCategoryProvider.notifier)
                        .state = null,
                    backgroundColor: AppTheme.primary.withOpacity(0.1),
                    labelStyle: const TextStyle(color: AppTheme.primary),
                  ),
                ],
              ),
            ),

          // ── Product List ─────────────────────────────────────────
          Expanded(
            child: productsAsync.when(
              loading: () => const AppLoading(),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (products) {
                if (products.isEmpty) {
                  return EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: query.isNotEmpty
                        ? 'No products found'
                        : 'No products yet',
                    subtitle: query.isNotEmpty
                        ? 'Try a different search term'
                        : 'Add your first product to get started',
                    actionLabel:
                        query.isEmpty ? 'Add Product' : null,
                    onAction: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ProductFormScreen()),
                    ),
                  );
                }

                return ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  itemCount: products.length,
                  itemBuilder: (ctx, i) {
                    final product = products[i];
                    return Slidable(
                      key: ValueKey(product.id),
                      endActionPane: ActionPane(
                        motion: const DrawerMotion(),
                        children: [
                          SlidableAction(
                            onPressed: (_) => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProductFormScreen(product: product),
                              ),
                            ),
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            icon: Icons.edit_outlined,
                            label: 'Edit',
                            borderRadius: const BorderRadius.horizontal(
                                left: Radius.circular(12)),
                          ),
                          SlidableAction(
                            onPressed: (_) =>
                                _confirmDelete(context, ref, product),
                            backgroundColor: AppTheme.danger,
                            foregroundColor: Colors.white,
                            icon: Icons.delete_outline,
                            label: 'Delete',
                            borderRadius: const BorderRadius.horizontal(
                                right: Radius.circular(12)),
                          ),
                        ],
                      ),
                      child: ProductListTile(
                        product: product,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ProductDetailScreen(product: product),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProductFormScreen()),
        ),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Product'),
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product?'),
        content: Text(
            'Are you sure you want to delete "${product.name}"? This action cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref
          .read(firebaseServiceProvider)
          .deleteProduct(product.id);
    }
  }
}

class _CategoryFilterButton extends ConsumerWidget {
  final String? selectedCategory;

  const _CategoryFilterButton({this.selectedCategory});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      icon: Icon(
        Icons.filter_list,
        color: selectedCategory != null ? AppTheme.primary : AppTheme.textSecondary,
      ),
      onPressed: () async {
        final categories = AppConstants.defaultCategories;
        final selected = await showModalBottomSheet<String>(
          context: context,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (ctx) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Text('Filter by Category',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              if (selectedCategory != null)
                ListTile(
                  leading: const Icon(Icons.clear),
                  title: const Text('Clear filter'),
                  onTap: () => Navigator.pop(ctx, '__clear__'),
                ),
              ...categories.map((cat) => ListTile(
                    leading: const Icon(Icons.label_outline),
                    title: Text(cat),
                    trailing: cat == selectedCategory
                        ? const Icon(Icons.check, color: AppTheme.primary)
                        : null,
                    onTap: () => Navigator.pop(ctx, cat),
                  )),
            ],
          ),
        );
        if (selected == '__clear__') {
          ref.read(selectedCategoryProvider.notifier).state = null;
        } else if (selected != null) {
          ref.read(selectedCategoryProvider.notifier).state = selected;
        }
      },
    );
  }
}

// AppConstants needs to be imported
class AppConstants {
  static const List<String> defaultCategories = [
    'Electronics', 'Clothing', 'Food & Beverage',
    'Hardware', 'Office Supplies', 'Other',
  ];
}