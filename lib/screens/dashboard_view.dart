import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../models/models.dart';

class DashboardView extends StatefulWidget {
  final List<ProductItem> products;
  final List<WarehouseModel> warehouses;
  final List<Map<String, dynamic>> movements;
  final bool canSeeCosts;

  const DashboardView({
    super.key,
    required this.products,
    required this.warehouses,
    required this.movements,
    required this.canSeeCosts,
  });

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  String? _selectedWarehouseId;

  @override
  Widget build(BuildContext context) {
    final currencyFmt = NumberFormat('#,##0', 'ru_RU');

    double totalValue = 0;
    int deficitCount = 0;
    int outOfStockCount = 0;

    for (final p in widget.products) {
      double qty = 0;
      double minSt = 0;
      for (final b in p.balances) {
        if (_selectedWarehouseId == null ||
            b.warehouseId == _selectedWarehouseId) {
          qty += b.quantity;
          minSt += b.minStock;
        }
      }
      if (qty <= 0) {
        outOfStockCount++;
      } else if (qty < minSt) {
        deficitCount++;
      }
      if (widget.canSeeCosts && p.costPrice != null) {
        totalValue += qty * p.costPrice!;
      }
    }

    // Расчёт движений за последние 7 дней для графика
    final now = DateTime.now();
    final incomingByDay = List<double>.filled(7, 0);
    final outgoingByDay = List<double>.filled(7, 0);

    for (final m in widget.movements) {
      final dt = DateTime.tryParse(m['created_at'] ?? '');
      if (dt == null) continue;
      final diff = now.difference(dt).inDays;
      if (diff >= 0 && diff < 7) {
        final idx = 6 - diff;
        final qty = (m['quantity'] as num).toDouble();
        if (m['type'] == 'receipt' || m['type'] == 'return') {
          incomingByDay[idx] += qty;
        } else if (m['type'] == 'issue' || m['type'] == 'write_off') {
          outgoingByDay[idx] += qty;
        }
      }
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            const Text('Оперативная сводка склада',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            SizedBox(
              width: 280,
              child: DropdownButtonFormField<String?>(
                value: _selectedWarehouseId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Фильтр по складу',
                  contentPadding:
                  EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: [
                  const DropdownMenuItem(
                      value: null,
                      child: Text('Все склады компании',
                          overflow: TextOverflow.ellipsis)),
                  ...widget.warehouses.map((w) => DropdownMenuItem(
                      value: w.id,
                      child: Text(w.name, overflow: TextOverflow.ellipsis))),
                ],
                onChanged: (v) => setState(() => _selectedWarehouseId = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final crossCount = constraints.maxWidth > 900
                ? 4
                : (constraints.maxWidth > 520 ? 2 : 1);
            return GridView.count(
              crossAxisCount: crossCount,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.3,
              children: [
                _kpiCard(
                  title: 'Стоимость запасов',
                  value: widget.canSeeCosts
                      ? '${currencyFmt.format(totalValue)} ₸'
                      : 'Скрыто (RLS)',
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppTheme.primary,
                ),
                _kpiCard(
                  title: 'Позиций в каталоге',
                  value: '${widget.products.length}',
                  icon: Icons.category_outlined,
                  color: AppTheme.secondary,
                ),
                _kpiCard(
                  title: 'К закупке (дефицит)',
                  value: '$deficitCount',
                  icon: Icons.warning_amber_rounded,
                  color: AppTheme.warning,
                ),
                _kpiCard(
                  title: 'Нет в наличии',
                  value: '$outOfStockCount',
                  icon: Icons.error_outline_rounded,
                  color: AppTheme.danger,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Динамика прихода и расхода за 7 дней',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text('Зелёный — поступления, синий — выдачи и списания',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 20),
                SizedBox(
                  height: 210,
                  child: BarChart(
                    BarChartData(
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: true, drawVerticalLine: false),
                      titlesData: FlTitlesData(
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (val, _) {
                              final day = now.subtract(
                                  Duration(days: 6 - val.toInt()));
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(DateFormat('dd.MM').format(day),
                                    style: const TextStyle(fontSize: 11)),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(7, (i) {
                        return BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: incomingByDay[i],
                              color: AppTheme.primary,
                              width: 12,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            BarChartRodData(
                              toY: outgoingByDay[i],
                              color: const Color(0xFF64748B),
                              width: 12,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text('Последние складские операции (Realtime)',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (widget.movements.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Операций пока нет')),
            ),
          )
        else
          ...widget.movements.take(12).map((m) {
            final prod = m['products'] ?? {};
            final author = m['profiles']?['full_name'] ?? 'Сотрудник';
            final type = m['type'] as String;
            final isPlus = type == 'receipt' || type == 'return';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: (isPlus ? AppTheme.success : AppTheme.warning)
                      .withValues(alpha: 0.14),
                  child: Icon(
                    isPlus ? Icons.arrow_downward : Icons.arrow_upward,
                    color: isPlus ? AppTheme.success : AppTheme.warning,
                    size: 20,
                  ),
                ),
                title: Text('${prod['name'] ?? 'Товар'} (${prod['sku'] ?? ''})',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    'Тип: ${_translateType(type)} • Автор: $author • ${m['reason'] ?? ''}'),
                trailing: Text(
                  '${isPlus ? '+' : '-'}${m['quantity']} ${prod['unit'] ?? ''}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: isPlus ? AppTheme.success : AppTheme.danger,
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  String _translateType(String t) {
    switch (t) {
      case 'receipt':
        return 'Поступление';
      case 'issue':
        return 'Выдача';
      case 'write_off':
        return 'Списание';
      case 'return':
        return 'Возврат';
      case 'transfer':
        return 'Перемещение';
      case 'adjustment':
        return 'Корректировка';
      default:
        return t;
    }
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black54),
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
