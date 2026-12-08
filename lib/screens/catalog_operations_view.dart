import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/warehouse_service.dart';

class CatalogOperationsView extends StatefulWidget {
  final List<ProductItem> products;
  final List<WarehouseModel> warehouses;
  final UserRole role;
  final WarehouseService service;
  final VoidCallback onRefresh;

  const CatalogOperationsView({
    super.key,
    required this.products,
    required this.warehouses,
    required this.role,
    required this.service,
    required this.onRefresh,
  });

  @override
  State<CatalogOperationsView> createState() => _CatalogOperationsViewState();
}

class _CatalogOperationsViewState extends State<CatalogOperationsView> {
  String _search = '';
  bool _onlyDeficit = false;

  bool get _canOperate =>
      widget.role == UserRole.manager || widget.role == UserRole.storekeeper;

  bool get _isMobileCameraSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  void _openScanner() {
    if (!_isMobileCameraSupported) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Камера сканера доступна на Android/iOS. Введите штрихкод в строку поиска.'),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Сканер штрихкода')),
          body: MobileScanner(
            onDetect: (capture) {
              final code = capture.barcodes.firstOrNull?.rawValue;
              if (code != null && code.isNotEmpty) {
                Navigator.pop(context);
                setState(() => _search = code);
                final found = widget.products
                    .where((p) => p.barcode == code || p.sku == code)
                    .firstOrNull;
                if (found != null) {
                  _showProductSheet(found);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content:
                            Text('Неизвестный штрихкод: $code. Товар не найден.')),
                  );
                }
              }
            },
          ),
        ),
      ),
    );
  }

  void _showProductSheet(ProductItem product) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.sku,
                            style: const TextStyle(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.w700)),
                        Text(product.name,
                            style: const TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w800)),
                        Text(
                            'Штрихкод: ${product.barcode} • Категория: ${product.categoryName}',
                            style: const TextStyle(
                                color: Colors.black54, fontSize: 13)),
                      ],
                    ),
                  ),
                  if (product.costPrice != null)
                    Chip(
                      label: Text('Закуп: ${product.costPrice} ₸',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Остатки по складам:',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ...product.balances.map((b) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(b.warehouseName),
                    subtitle: Text('Ячейка: ${b.storageLocation ?? 'Не задана'}'),
                    trailing: Text('${b.quantity} ${product.unit}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                  )),
              if (_canOperate) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openOperationDialog(product, 'receipt');
                      },
                      icon: const Icon(Icons.add_box_outlined),
                      label: const Text('Приёмка'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openOperationDialog(product, 'issue');
                      },
                      icon: const Icon(Icons.outbox_outlined),
                      label: const Text('Выдача'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openOperationDialog(product, 'transfer');
                      },
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Перемещение'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openOperationDialog(product, 'write_off');
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Списание'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _openOperationDialog(ProductItem product, String type) {
    final qtyCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController();
    final recipientCtrl = TextEditingController();
    String fromWh = widget.warehouses.first.id;
    String toWh = widget.warehouses.length > 1
        ? widget.warehouses[1].id
        : widget.warehouses.first.id;
    // Фиксируем operationId до отправки для защиты от дублей при сбое сети
    final operationId = const Uuid().v4();
    bool submitting = false;

    final titles = {
      'receipt': 'Приёмка товара на склад',
      'issue': 'Выдача товара со склада',
      'write_off': 'Списание товара',
      'transfer': 'Перемещение между складами',
    };

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(titles[type] ?? 'Операция'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(product.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                if (type != 'receipt')
                  DropdownButtonFormField<String>(
                    value: fromWh,
                    decoration:
                        const InputDecoration(labelText: 'Склад списания'),
                    items: widget.warehouses
                        .map((w) =>
                            DropdownMenuItem(value: w.id, child: Text(w.name)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => fromWh = v!),
                  ),
                if (type == 'receipt' || type == 'transfer') ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: toWh,
                    decoration:
                        const InputDecoration(labelText: 'Склад получения'),
                    items: widget.warehouses
                        .map((w) =>
                            DropdownMenuItem(value: w.id, child: Text(w.name)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => toWh = v!),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: qtyCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: 'Количество (${product.unit})'),
                ),
                if (type == 'issue') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: recipientCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Получатель (ФИО / бригада)'),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  decoration: InputDecoration(
                    labelText: type == 'write_off'
                        ? 'Причина списания (обязательно)'
                        : 'Основание / комментарий',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: submitting ? null : () => Navigator.pop(ctx),
                child: const Text('Отмена')),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final qty = double.tryParse(
                              qtyCtrl.text.replaceAll(',', '.')) ??
                          0;
                      if (qty <= 0) return;
                      setDialogState(() => submitting = true);
                      try {
                        await widget.service.executeMovement(
                          operationId: operationId,
                          type: type,
                          productId: product.id,
                          fromWarehouseId: type == 'receipt' ? null : fromWh,
                          toWarehouseId: (type == 'receipt' || type == 'transfer')
                              ? toWh
                              : null,
                          quantity: qty,
                          reason: reasonCtrl.text.trim(),
                          recipientName: recipientCtrl.text.trim(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        widget.onRefresh();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Операция успешно проведена')),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppTheme.danger,
                              content: Text('Отклонено сервером: $e'),
                            ),
                          );
                        }
                      }
                    },
              child: const Text('Подтвердить'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.products.where((p) {
      final matchesSearch = _search.isEmpty ||
          p.name.toLowerCase().contains(_search.toLowerCase()) ||
          p.sku.toLowerCase().contains(_search.toLowerCase()) ||
          p.barcode.contains(_search);
      final matchesDeficit =
          !_onlyDeficit || p.isLowStock || p.isOutOfStock;
      return matchesSearch && matchesDeficit;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Поиск по названию, артикулу или штрихкоду...',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                onPressed: _openScanner,
                tooltip: 'Сканировать штрихкод',
                icon: const Icon(Icons.qr_code_scanner_rounded),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Дефицит'),
                selected: _onlyDeficit,
                onSelected: (v) => setState(() => _onlyDeficit = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('Товары не найдены'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final statusColor = item.isOutOfStock
                        ? AppTheme.danger
                        : (item.isLowStock
                            ? AppTheme.warning
                            : AppTheme.success);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () => _showProductSheet(item),
                        leading: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: item.imageUrl != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(item.imageUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(
                                          Icons.inventory_2_outlined)),
                                )
                              : const Icon(Icons.inventory_2_outlined,
                                  color: AppTheme.primary),
                        ),
                        title: Text(item.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                            '${item.sku} • ${item.categoryName}${item.costPrice != null ? ' • Закуп: ${item.costPrice} ₸' : ''}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${item.totalQuantity} ${item.unit}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: statusColor,
                              ),
                            ),
                            Text(
                              item.isOutOfStock
                                  ? 'Нет в наличии'
                                  : (item.isLowStock
                                      ? 'Ниже минимума'
                                      : 'В норме'),
                              style: TextStyle(fontSize: 11, color: statusColor),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
