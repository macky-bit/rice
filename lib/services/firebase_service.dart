import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/product.dart';
import '../models/stock_movement.dart';
import '../utils/app_theme.dart';

class FirebaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  // ─── Collections ───────────────────────────────────────────────────────────
  CollectionReference get _products =>
      _db.collection(AppConstants.productsCollection);
  CollectionReference get _movements =>
      _db.collection(AppConstants.movementsCollection);
  CollectionReference get _sales =>
      _db.collection(AppConstants.salesCollection);

  // ─── Products ──────────────────────────────────────────────────────────────

  Stream<List<Product>> watchProducts() {
    return _products
        .orderBy('name')
        .snapshots()
        .map((snap) => snap.docs.map(Product.fromFirestore).toList());
  }

  Future<List<Product>> getProducts() async {
    final snap = await _products.orderBy('name').get();
    return snap.docs.map(Product.fromFirestore).toList();
  }

  Future<Product?> getProduct(String id) async {
    final doc = await _products.doc(id).get();
    if (!doc.exists) return null;
    return Product.fromFirestore(doc);
  }

  Future<String> addProduct(Product product) async {
    final id = _uuid.v4();
    await _products.doc(id).set(product.copyWith(id: id).toFirestore());
    return id;
  }

  Future<void> updateProduct(Product product) async {
    await _products.doc(product.id).update(
          product.copyWith(updatedAt: DateTime.now()).toFirestore(),
        );
  }

  Future<void> deleteProduct(String productId) async {
    await _products.doc(productId).delete();
  }

  // ─── Stock Movements ───────────────────────────────────────────────────────

  Stream<List<StockMovement>> watchMovements({String? productId, int limit = 50}) {
    Query query = _movements.orderBy('timestamp', descending: true);
    if (productId != null) {
      query = query.where('productId', isEqualTo: productId);
    }
    return query
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(StockMovement.fromFirestore).toList());
  }

  Future<void> recordStockMovement({
    required Product product,
    required MovementType type,
    required int quantity,
    double? unitPrice,
    String? referenceNumber,
    String? notes,
  }) async {
    final isInbound = type == MovementType.stockIn ||
        type == MovementType.purchase;
    final actualQty = isInbound ? quantity.abs() : -quantity.abs();
    final newStock = product.currentStock + actualQty;

    if (newStock < 0) {
      throw Exception('Insufficient stock. Available: ${product.currentStock}');
    }

    final batch = _db.batch();

    // Record the movement
    final movementRef = _movements.doc(_uuid.v4());
    final movement = StockMovement(
      id: movementRef.id,
      productId: product.id,
      productName: product.name,
      productSku: product.sku,
      type: type,
      quantity: quantity.abs(),
      stockBefore: product.currentStock,
      stockAfter: newStock,
      unitPrice: unitPrice,
      referenceNumber: referenceNumber,
      notes: notes,
      timestamp: DateTime.now(),
    );
    batch.set(movementRef, movement.toFirestore());

    // Update product stock
    batch.update(_products.doc(product.id), {
      'currentStock': newStock,
      'updatedAt': Timestamp.now(),
    });

    await batch.commit();
  }

  // ─── Sales / POS ───────────────────────────────────────────────────────────

  Stream<List<Sale>> watchSales({int limit = 50}) {
    return _sales
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(Sale.fromFirestore).toList());
  }

  Future<Sale> processSale({
    required List<SaleItem> items,
    required double discount,
    required double taxRate,
    required String paymentMethod,
    String? notes,
  }) async {
    final batch = _db.batch();
    final saleId = _uuid.v4();

    // Pre-fetch all products to validate stock
    final productDocs = await Future.wait(
      items.map((item) => _products.doc(item.productId).get()),
    );

    final products = productDocs.map(Product.fromFirestore).toList();
    for (int i = 0; i < products.length; i++) {
      if (products[i].currentStock < items[i].quantity) {
        throw Exception(
          'Insufficient stock for "${products[i].name}". '
          'Available: ${products[i].currentStock}, '
          'Requested: ${items[i].quantity}',
        );
      }
    }

    final subtotal = items.fold(0.0, (sum, item) => sum + item.total);
    final discountedAmount = subtotal - discount;
    final taxAmount = discountedAmount * (taxRate / 100);
    final total = discountedAmount + taxAmount;

    final receiptNumber =
        'RCP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    final sale = Sale(
      id: saleId,
      receiptNumber: receiptNumber,
      items: items,
      subtotal: subtotal,
      discount: discount,
      tax: taxAmount,
      total: total,
      paymentMethod: paymentMethod,
      timestamp: DateTime.now(),
      notes: notes,
    );

    // Save sale
    batch.set(_sales.doc(saleId), sale.toFirestore());

    // Deduct stock and record movements
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final product = products[i];
      final newStock = product.currentStock - item.quantity;

      batch.update(_products.doc(item.productId), {
        'currentStock': newStock,
        'updatedAt': Timestamp.now(),
      });

      final movementRef = _movements.doc(_uuid.v4());
      final movement = StockMovement(
        id: movementRef.id,
        productId: item.productId,
        productName: item.productName,
        productSku: item.productSku,
        type: MovementType.sale,
        quantity: item.quantity,
        stockBefore: product.currentStock,
        stockAfter: newStock,
        unitPrice: item.unitPrice,
        referenceNumber: receiptNumber,
        notes: 'POS Sale',
        timestamp: DateTime.now(),
      );
      batch.set(movementRef, movement.toFirestore());
    }

    await batch.commit();
    return sale;
  }

  // ─── Dashboard Stats ───────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getDashboardStats() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    final results = await Future.wait([
      _products.get(),
      _sales
          .where('timestamp',
              isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
          .get(),
      _movements
          .where('timestamp',
              isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
          .get(),
    ]);

    final products = (results[0] as QuerySnapshot)
        .docs
        .map(Product.fromFirestore)
        .toList();
    final todaySales = (results[1] as QuerySnapshot)
        .docs
        .map(Sale.fromFirestore)
        .toList();

    final totalProducts = products.length;
    final lowStockCount = products.where((p) => p.isLowStock).length;
    final outOfStockCount = products.where((p) => p.isOutOfStock).length;
    final totalStockValue =
        products.fold(0.0, (sum, p) => sum + p.stockValue);
    final todayRevenue =
        todaySales.fold(0.0, (sum, s) => sum + s.total);
    final todayTransactions = todaySales.length;

    return {
      'totalProducts': totalProducts,
      'lowStockCount': lowStockCount,
      'outOfStockCount': outOfStockCount,
      'totalStockValue': totalStockValue,
      'todayRevenue': todayRevenue,
      'todayTransactions': todayTransactions,
    };
  }

  Future<List<Map<String, dynamic>>> getWeeklySales() async {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));

    final snap = await _sales
        .where('timestamp',
            isGreaterThanOrEqualTo: Timestamp.fromDate(weekAgo))
        .orderBy('timestamp')
        .get();

    final sales = snap.docs.map(Sale.fromFirestore).toList();
    final Map<String, double> dailyTotals = {};

    for (final sale in sales) {
      final day =
          '${sale.timestamp.month}/${sale.timestamp.day}';
      dailyTotals[day] = (dailyTotals[day] ?? 0) + sale.total;
    }

    return dailyTotals.entries
        .map((e) => {'day': e.key, 'revenue': e.value})
        .toList();
  }
}