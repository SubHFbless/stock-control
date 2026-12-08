import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/warehouse_service.dart';

class RequestsAndInventoryView extends StatefulWidget {
  final WarehouseService service;
  final UserRole role;
  final List<ProductItem> products;
  final List<WarehouseModel> warehouses;
  final VoidCallback onRefresh;

  const RequestsAndInventoryView({
    super.key,
    required this.service,
    required this.role,
    required this.products,
    required this.warehouses,
    required this.onRefresh,
  });

  @override
  State<RequestsAndInventoryView> createState() =>
      _RequestsAndInventoryViewState();
}

class _RequestsAndInventoryViewState extends State<RequestsAndInventoryView> {
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final reqs = await widget.service.getRequests();
      final inv = (widget.role == UserRole.manager ||
              widget.role == UserRole.storekeeper)
          ? await widget.service.getInventorySessions()
          : <Map<String, dynamic>>[];
      if (mounted) {
        setState(() {
          _requests = reqs;
          _sessions = inv;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openCreateRequestDialog() {
    if (widget.products.isEmpty || widget.warehouses.isEmpty) return;
    String selectedProduct = widget.products.first.id;
    String selectedWh = widget.warehouses.first.id;
    final qtyCtrl = TextEditingController(text: '2');
    final commentCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Новая заявка на материалы'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: selectedWh,
              decoration: const InputDecoration(labelText: 'Склад получения'),
              items: widget.warehouses
                  .map((w) =>
                      DropdownMenuItem(value: w.id, child: Text(w.name)))
                  .toList(),
              onChanged: (v) => selectedWh = v!,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: selectedProduct,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Материал / товар'),
              items: widget.products
                  .map((p) =>
                      DropdownMenuItem(value: p.id, child: Text(p.name)))
                  .toList(),
              onChanged: (v) => selectedProduct = v!,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Количество'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: commentCtrl,
              decoration: const InputDecoration(labelText: 'Назначение / объект'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(
            onPressed: () async {
              final qty = double.tryParse(qtyCtrl.text) ?? 1;
              await widget.service.createRequest(
                warehouseId: selectedWh,
                productId: selectedProduct,
                quantity: qty,
                comment: commentCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
            },
            child: const Text('Отправить заявку'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final showInventory = widget.role == UserRole.manager ||
        widget.role == UserRole.storekeeper;

    return DefaultTabController(
      length: showInventory ? 2 : 1,
      child: Column(
        children: [
          TabBar(
            tabs: [
              const Tab(text: 'Заявки на материалы'),
              if (showInventory) const Tab(text: 'Инвентаризация'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildRequestsList(),
                if (showInventory) _buildInventoryList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsList() {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateRequestDialog,
        icon: const Icon(Icons.add),
        label: const Text('Создать заявку'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _requests.length,
        itemBuilder: (context, index) {
          final r = _requests[index];
          final status = r['status'] as String;
          final items = (r['request_items'] as List? ?? []);
          final firstItem = items.isNotEmpty ? items.first : null;

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              title: Text(
                  '${r['request_number']} • ${firstItem?['products']?['name'] ?? 'Позиции'} (${firstItem?['quantity'] ?? 0})',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                  'Автор: ${r['profiles']?['full_name'] ?? ''} • Статус: $status'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (status == 'new' && widget.role == UserRole.manager)
                    FilledButton.tonal(
                      onPressed: () async {
                        await widget.service
                            .updateRequestStatus(r['id'], 'approved');
                        _load();
                      },
                      child: const Text('Одобрить'),
                    ),
                  if (status == 'approved' &&
                      (widget.role == UserRole.storekeeper ||
                          widget.role == UserRole.manager) &&
                      firstItem != null)
                    FilledButton(
                      onPressed: () async {
                        try {
                          await widget.service.executeMovement(
                            type: 'issue',
                            productId: firstItem['product_id'],
                            fromWarehouseId: r['warehouse_id'],
                            quantity: (firstItem['quantity'] as num).toDouble(),
                            recipientName:
                                r['profiles']?['full_name'] ?? 'Сотрудник',
                            reason: 'Выдача по заявке ${r['request_number']}',
                            relatedRequestId: r['id'],
                          );
                          _load();
                          widget.onRefresh();
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: AppTheme.danger,
                                content: Text('$e'),
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('Выдать'),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInventoryList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _sessions.length,
      itemBuilder: (context, index) {
        final s = _sessions[index];
        final status = s['status'] as String;
        final items = (s['inventory_items'] as List? ?? []);
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ExpansionTile(
            title: Text(
                'Инвентаризация • ${s['warehouses']?['name'] ?? 'Склад'}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Статус: $status • Позиций: ${items.length}'),
            trailing: (status == 'pending_approval' &&
                    widget.role == UserRole.manager)
                ? FilledButton(
                    onPressed: () async {
                      try {
                        await widget.service.approveInventorySession(s['id']);
                        _load();
                        widget.onRefresh();
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppTheme.danger,
                              content: Text('$e'),
                            ),
                          );
                        }
                      }
                    },
                    child: const Text('Утвердить'),
                  )
                : Chip(label: Text(status)),
            children: items.map((it) {
              final sys = (it['system_qty'] as num).toDouble();
              final act = (it['actual_qty'] as num).toDouble();
              final diff = act - sys;
              return ListTile(
                dense: true,
                title: Text('${it['products']?['name'] ?? ''}'),
                subtitle: Text('Учёт: $sys • Факт: $act'),
                trailing: Text(
                  diff == 0 ? '0' : (diff > 0 ? '+$diff' : '$diff'),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: diff == 0
                        ? Colors.black54
                        : (diff > 0 ? AppTheme.success : AppTheme.danger),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}
