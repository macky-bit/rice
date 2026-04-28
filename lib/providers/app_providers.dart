import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../models/stock_movement.dart';
import '../services/firebase_service.dart';

// ─── Service Provider ─────────────────────────────────────────────────────────
final firebaseServiceProvider = Provider<FirebaseService>((ref) {
  return FirebaseService();
});

// ─── Products ─────────────────────────────────────────────────────────────────
final productsStreamProvider = StreamProvider<List<Product>>((ref) {
  return ref.watch(firebaseServiceProvider).watchProducts();
});

final productSearchQueryProvider = StateProvider<String>((ref) => '');
final selectedCategoryProvider = StateProvider<String?>((ref) => null);

final filteredProductsProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final productsAsync = ref.watch(productsStreamProvider);
  final query = ref.watch(productSearchQueryProvider).toLowerCase();
  final category = ref.watch(selectedCategoryProvider);

  return productsAsync.whenData((products) {
    return products.where((p) {
      final matchesQuery = query.isEmpty ||
          p.name.toLowerCase().contains(query) ||
          p.sku.toLowerCase().contains(query);
      final matchesCategory = category == null || p.category == category;
      return matchesQuery && matchesCategory;
    }).toList();
  });
});

final lowStockProductsProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final productsAsync = ref.watch(productsStreamProvider);
  return productsAsync.whenData(
    (products) => products.where((p) => p.isLowStock).toList(),
  );
});

// ─── Movements ────────────────────────────────────────────────────────────────
final movementsStreamProvider =
    StreamProvider.family<List<StockMovement>, String?>((ref, productId) {
  return ref
      .watch(firebaseServiceProvider)
      .watchMovements(productId: productId);
});

// ─── Sales ────────────────────────────────────────────────────────────────────
final salesStreamProvider = StreamProvider<List<Sale>>((ref) {
  return ref.watch(firebaseServiceProvider).watchSales();
});

// ─── POS Cart ─────────────────────────────────────────────────────────────────
class CartNotifier extends StateNotifier<List<SaleItem>> {
  CartNotifier() : super([]);

  void addItem(Product product, int quantity) {
    final existingIdx = state.indexWhere((i) => i.productId == product.id);
    if (existingIdx >= 0) {
      final updated = List<SaleItem>.from(state);
      final existing = updated[existingIdx];
      updated[existingIdx] = SaleItem(
        productId: existing.productId,
        productName: existing.productName,
        productSku: existing.productSku,
        quantity: existing.quantity + quantity,
        unitPrice: existing.unitPrice,
      );
      state = updated;
    } else {
      state = [
        ...state,
        SaleItem(
          productId: product.id,
          productName: product.name,
          productSku: product.sku,
          quantity: quantity,
          unitPrice: product.sellingPrice,
        ),
      ];
    }
  }

  void updateQuantity(String productId, int quantity) {
    if (quantity <= 0) {
      removeItem(productId);
      return;
    }
    state = state.map((item) {
      if (item.productId == productId) {
        return SaleItem(
          productId: item.productId,
          productName: item.productName,
          productSku: item.productSku,
          quantity: quantity,
          unitPrice: item.unitPrice,
        );
      }
      return item;
    }).toList();
  }

  void removeItem(String productId) {
    state = state.where((i) => i.productId != productId).toList();
  }

  void clearCart() {
    state = [];
  }

  double get subtotal => state.fold(0.0, (sum, item) => sum + item.total);
  int get itemCount => state.fold(0, (sum, item) => sum + item.quantity);
}

final cartProvider =
    StateNotifierProvider<CartNotifier, List<SaleItem>>((ref) {
  return CartNotifier();
});

final cartSubtotalProvider = Provider<double>((ref) {
  return ref.watch(cartProvider.notifier).subtotal;
});

final cartItemCountProvider = Provider<int>((ref) {
  return ref.watch(cartProvider.notifier).itemCount;
});

// ─── Dashboard ────────────────────────────────────────────────────────────────
final dashboardStatsProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  // Rebuild when products or sales change
  ref.watch(productsStreamProvider);
  ref.watch(salesStreamProvider);
  return ref.watch(firebaseServiceProvider).getDashboardStats();
});