import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/stock_movement.dart';
import '../../providers/app_providers.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common_widgets.dart';

class StockMovementsScreen extends ConsumerWidget {
  const StockMovementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movementsAsync = ref.watch(movementsStreamProvider(null));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock Movements'),
      ),
      body: Column(
        children: [
          // ── Legend ────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                _LegendChip(
                    label: 'All', color: AppTheme.primary, selected: true),
                const SizedBox(width: 8),
                _LegendChip(
                    label: 'Stock In', color: AppTheme.stockIn),
                const SizedBox(width: 8),
                _LegendChip(
                    label: 'Stock Out', color: AppTheme.stockOut),
                const SizedBox(width: 8),
                _LegendChip(label: 'Sales', color: AppTheme.secondary),
              ],
            ),
          ),

          // ── Movement List ─────────────────────────────────────
          Expanded(
            child: movementsAsync.when(
              loading: () => const AppLoading(),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (movements) {
                if (movements.isEmpty) {
                  return const EmptyState(
                    icon: Icons.swap_horiz,
                    title: 'No movements yet',
                    subtitle: 'Record stock in/out to track changes',
                  );
                }

                // Group by date
                final grouped = <String, List<StockMovement>>{};
                for (final m in movements) {
                  final key = DateFormat('MMMM d, yyyy').format(m.timestamp);
                  grouped.putIfAbsent(key, () => []).add(m);
                }

                return ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: grouped.length,
                  itemBuilder: (ctx, i) {
                    final date = grouped.keys.elementAt(i);
                    final dayMovements = grouped[date]!;
                    final dayIn = dayMovements
                        .where((m) => m.type.isInbound)
                        .fold(0, (s, m) => s + m.quantity);
                    final dayOut = dayMovements
                        .where((m) => !m.type.isInbound)
                        .fold(0, (s, m) => s + m.quantity);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Text(
                                date,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              if (dayIn > 0)
                                Text(
                                  '+$dayIn',
                                  style: const TextStyle(
                                    color: AppTheme.stockIn,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              if (dayIn > 0 && dayOut > 0)
                                const Text(' / ',
                                    style: TextStyle(
                                        color: AppTheme.textSecondary)),
                              if (dayOut > 0)
                                Text(
                                  '-$dayOut',
                                  style: const TextStyle(
                                    color: AppTheme.stockOut,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        ...dayMovements
                            .map((m) => MovementTile(movement: m)),
                        const SizedBox(height: 8),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;

  const _LegendChip({
    required this.label,
    required this.color,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: selected ? color.withOpacity(0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}