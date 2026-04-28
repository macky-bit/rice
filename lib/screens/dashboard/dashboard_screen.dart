import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../providers/app_providers.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common_widgets.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    final lowStockAsync = ref.watch(lowStockProductsProvider);
    final movementsAsync = ref.watch(movementsStreamProvider(null));
    final currency = NumberFormat.currency(symbol: '₱', decimalDigits: 2);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('StockPro'),
            Text(
              'Dashboard',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {},
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: () async {
          ref.invalidate(dashboardStatsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── Stats Grid ──────────────────────────────────────────
            statsAsync.when(
              loading: () => const SizedBox(
                height: 200,
                child: AppLoading(),
              ),
              error: (e, _) => Text('Error: $e'),
              data: (stats) => Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          title: "Today's Revenue",
                          value: currency.format(stats['todayRevenue']),
                          subtitle: '${stats['todayTransactions']} transactions',
                          icon: Icons.point_of_sale_outlined,
                          iconColor: AppTheme.secondary,
                          iconBg: AppTheme.secondary.withOpacity(0.1),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          title: 'Total Products',
                          value: '${stats['totalProducts']}',
                          icon: Icons.inventory_2_outlined,
                          iconColor: AppTheme.primary,
                          iconBg: AppTheme.primary.withOpacity(0.1),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          title: 'Low Stock',
                          value: '${stats['lowStockCount']}',
                          subtitle: '${stats['outOfStockCount']} out of stock',
                          icon: Icons.warning_amber_outlined,
                          iconColor: AppTheme.warning,
                          iconBg: AppTheme.warning.withOpacity(0.1),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          title: 'Stock Value',
                          value: currency.format(stats['totalStockValue']),
                          icon: Icons.account_balance_wallet_outlined,
                          iconColor: AppTheme.primary,
                          iconBg: AppTheme.primary.withOpacity(0.1),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Low Stock Alert ─────────────────────────────────────
            lowStockAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (products) {
                if (products.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: '⚠️ Low Stock Alerts',
                      actionLabel: 'View All',
                      onAction: () {},
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.warning.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.warning.withOpacity(0.3),
                        ),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: products.take(3).length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                        ),
                        itemBuilder: (ctx, i) {
                          final p = products[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppTheme.warning.withOpacity(0.15),
                              child: Text(
                                p.name[0],
                                style: const TextStyle(
                                  color: AppTheme.warning,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Text(p.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text('SKU: ${p.sku}'),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${p.currentStock} ${p.unit}',
                                  style: const TextStyle(
                                    color: AppTheme.danger,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  'Min: ${p.minStockLevel}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                );
              },
            ),

            // ── Recent Movements ────────────────────────────────────
            SectionHeader(
              title: 'Recent Movements',
              actionLabel: 'View All',
              onAction: () {},
            ),
            movementsAsync.when(
              loading: () => const AppLoading(),
              error: (e, _) => Text('Error: $e'),
              data: (movements) {
                if (movements.isEmpty) {
                  return const EmptyState(
                    icon: Icons.swap_horiz,
                    title: 'No movements yet',
                    subtitle: 'Stock movements will appear here',
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: movements.take(5).length,
                  itemBuilder: (ctx, i) =>
                      MovementTile(movement: movements[i]),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}