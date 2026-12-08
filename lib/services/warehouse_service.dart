import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';

class WarehouseService {
  final SupabaseClient _client;
  final Uuid _uuid = const Uuid();

  WarehouseService(this._client);

  Future<UserProfile?> getCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final data = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .single();
    return UserProfile.fromJson(data);
  }

  Future<List<WarehouseModel>> getWarehouses() async {
    final rows = await _client.from('warehouses').select().order('name');
    return (rows as List).map((e) => WarehouseModel.fromJson(e)).toList();
  }

  Future<List<ProductItem>> getProductsWithBalances({required bool canSeeCosts}) async {
    final productsRows = await _client
        .from('products')
        .select('*, categories(name), stock_balances(*, warehouses(name))')
        .order('sku');

    final costMap = <String, double>{};
    if (canSeeCosts) {
      try {
        final costRows = await _client.from('product_costs').select();
        for (final c in (costRows as List)) {
          costMap[c['product_id'] as String] = (c['cost_price'] as num).toDouble();
        }
      } catch (_) {
        // RLS заблокирует цены для неавторизованных ролей
      }
    }

    return (productsRows as List).map((p) {
      final balancesRaw = (p['stock_balances'] as List? ?? []);
      final balances = balancesRaw.map((b) {
        return StockBalanceItem(
          id: b['id'] as String,
          productId: b['product_id'] as String,
          warehouseId: b['warehouse_id'] as String,
          warehouseName: (b['warehouses']?['name'] as String?) ?? 'Склад',
          quantity: (b['quantity'] as num).toDouble(),
          minStock: (b['min_stock'] as num).toDouble(),
          safetyStock: (b['safety_stock'] as num).toDouble(),
          storageLocation: b['storage_location'] as String?,
          version: b['version'] as int? ?? 1,
        );
      }).toList();

      return ProductItem(
        id: p['id'] as String,
        sku: p['sku'] as String,
        barcode: p['barcode'] as String,
        name: p['name'] as String,
        unit: p['unit'] as String,
        isIntegerUnit: p['is_integer_unit'] as bool? ?? true,
        imageUrl: p['image_url'] as String?,
        categoryName: (p['categories']?['name'] as String?) ?? 'Без категории',
        costPrice: costMap[p['id'] as String],
        balances: balances,
      );
    }).toList();
  }

  Future<List<Map<String, dynamic>>> getRecentMovements({int limit = 40}) async {
    final rows = await _client
        .from('stock_movements')
        .select('*, products(name, sku, unit), profiles(full_name)')
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  /// Идемпотентная атомарная складская операция через RPC
  Future<Map<String, dynamic>> executeMovement({
    String? operationId,
    required String type,
    required String productId,
    String? fromWarehouseId,
    String? toWarehouseId,
    required double quantity,
    String? reason,
    String? recipientName,
    String? relatedRequestId,
  }) async {
    final opId = operationId ?? _uuid.v4();
    final response = await _client.rpc('execute_stock_movement', params: {
      'p_operation_id': opId,
      'p_type': type,
      'p_product_id': productId,
      'p_from_warehouse_id': fromWarehouseId,
      'p_to_warehouse_id': toWarehouseId,
      'p_quantity': quantity,
      'p_reason': reason,
      'p_recipient_name': recipientName,
      'p_related_request_id': relatedRequestId,
    });
    return Map<String, dynamic>.from(response as Map);
  }

  Future<List<PurchaseRecommendation>> getPurchaseRecommendations({int periodDays = 7}) async {
    final rows = await _client.rpc('get_purchase_recommendations', params: {
      'p_period_days': periodDays,
    });
    return (rows as List)
        .map((e) => PurchaseRecommendation.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getRequests() async {
    final rows = await _client
        .from('requests')
        .select('*, warehouses(name), profiles!requests_requester_id_fkey(full_name), request_items(*, products(name, sku, unit))')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> createRequest({
    required String warehouseId,
    required String productId,
    required double quantity,
    required String comment,
  }) async {
    final userId = _client.auth.currentUser!.id;
    final reqNumber = 'REQ-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final inserted = await _client
        .from('requests')
        .insert({
          'request_number': reqNumber,
          'warehouse_id': warehouseId,
          'requester_id': userId,
          'status': 'new',
          'comment': comment,
        })
        .select()
        .single();

    await _client.from('request_items').insert({
      'request_id': inserted['id'],
      'product_id': productId,
      'quantity': quantity,
    });
  }

  Future<void> updateRequestStatus(String requestId, String status) async {
    await _client.from('requests').update({
      'status': status,
      'approved_by': _client.auth.currentUser?.id,
    }).eq('id', requestId);
  }

  Future<List<Map<String, dynamic>>> getInventorySessions() async {
    final rows = await _client
        .from('inventory_sessions')
        .select('*, warehouses(name), profiles!inventory_sessions_created_by_fkey(full_name), inventory_items(*, products(name, sku, unit))')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> approveInventorySession(String sessionId) async {
    await _client.rpc('approve_inventory_session', params: {
      'p_session_id': sessionId,
    });
  }

  Future<List<Map<String, dynamic>>> getPurchaseOrders() async {
    final rows = await _client
        .from('purchase_orders')
        .select('*, suppliers(name), warehouses(name), purchase_items(*, products(name, sku, unit))')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> createQuickPurchaseOrder({
    required String warehouseId,
    required String productId,
    required double quantity,
    required double unitPrice,
  }) async {
    final suppliers = await _client.from('suppliers').select('id').limit(1);
    final supplierId = (suppliers as List).first['id'];
    final orderNumber = 'PO-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    final po = await _client
        .from('purchase_orders')
        .insert({
          'order_number': orderNumber,
          'supplier_id': supplierId,
          'warehouse_id': warehouseId,
          'status': 'ordered',
          'expected_date': DateTime.now().add(const Duration(days: 5)).toIso8601String().split('T').first,
          'created_by': _client.auth.currentUser!.id,
        })
        .select()
        .single();

    await _client.from('purchase_items').insert({
      'purchase_order_id': po['id'],
      'product_id': productId,
      'ordered_qty': quantity,
      'received_qty': 0,
      'unit_price': unitPrice,
    });
  }
}
