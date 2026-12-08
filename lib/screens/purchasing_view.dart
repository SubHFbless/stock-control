import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/warehouse_service.dart';

class PurchasingView extends StatefulWidget {
  final WarehouseService service;
  final List<WarehouseModel> warehouses;
  final VoidCallback onRefresh;

  const PurchasingView({
    super.key,
    required this.service,
    required this.warehouses,
    required this.onRefresh,
  });

  @override
  State<PurchasingView> createState() => _PurchasingViewState();
}

class _PurchasingViewState extends State<PurchasingView> {
  int _periodDays = 7;
  List<PurchaseRecommendation> _recommendations = [];
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final recs = await widget.service
          .getPurchaseRecommendations(periodDays: _periodDays);
      final orders = await widget.service.getPurchaseOrders();
      if (mounted) {
        setState(() {
          _recommendations = recs;
          _orders = orders;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Рекомендации к закупке'),
              Tab(text: 'Заказы поставщикам'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildRecommendationsTab(),
                _buildOrdersTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendationsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Расчёт: max(0, ср. расход × период + страховой запас − остаток − ожидаемое)',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
            const SizedBox(width: 12),
            DropdownButton<int>(
              value: _periodDays,
              items: const [
                DropdownMenuItem(value: 7, child: Text('Период: 7 дн.')),
                DropdownMenuItem(value: 14, child: Text('Период: 14 дн.')),
                DropdownMenuItem(value: 30, child: Text('Период: 30 дн.')),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() => _periodDays = v);
                  _loadData();
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_recommendations.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Все запасы обеспечены, закупка не требуется')),
            ),
          )
        else
          ..._recommendations.map((r) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text('${r.productName} (${r.sku})',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      'Остаток: ${r.currentStock} • Расход/день: ${r.avgDailyConsumption} • Ожидается: ${r.expectedIncoming}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${r.recommendedQty} ${r.unit}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primary,
                              fontSize: 15)),
                      const SizedBox(width: 10),
                      FilledButton.tonal(
                        onPressed: () async {
                          await widget.service.createQuickPurchaseOrder(
                            warehouseId: widget.warehouses.first.id,
                            productId: r.productId,
                            quantity: r.recommendedQty,
                            unitPrice: r.lastCostPrice ?? 1000,
                          );
                          await _loadData();
                          widget.onRefresh();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Заказ поставщику сформирован')),
                            );
                          }
                        },
                        child: const Text('Заказать'),
                      ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

  Widget _buildOrdersTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _orders.length,
      itemBuilder: (context, index) {
        final o = _orders[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            title: Text('${o['order_number']} — ${o['suppliers']?['name'] ?? ''}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
                'Склад: ${o['warehouses']?['name'] ?? ''} • Ожидается: ${o['expected_date'] ?? '-'}'),
            trailing: Chip(label: Text('${o['status']}')),
          ),
        );
      },
    );
  }
}
