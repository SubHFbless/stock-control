enum UserRole {
  manager('manager', 'Руководитель'),
  storekeeper('storekeeper', 'Кладовщик'),
  purchaser('purchaser', 'Снабженец'),
  employee('employee', 'Сотрудник');

  final String code;
  final String label;
  const UserRole(this.code, this.label);

  static UserRole fromCode(String? code) {
    return UserRole.values.firstWhere(
      (r) => r.code == code,
      orElse: () => UserRole.employee,
    );
  }
}

class UserProfile {
  final String id;
  final String fullName;
  final UserRole role;
  final String? department;

  UserProfile({
    required this.id,
    required this.fullName,
    required this.role,
    this.department,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? 'Пользователь',
      role: UserRole.fromCode(json['role'] as String?),
      department: json['department'] as String?,
    );
  }
}

class WarehouseModel {
  final String id;
  final String name;
  final String address;

  WarehouseModel({required this.id, required this.name, required this.address});

  factory WarehouseModel.fromJson(Map<String, dynamic> json) => WarehouseModel(
        id: json['id'] as String,
        name: json['name'] as String,
        address: json['address'] as String? ?? '',
      );
}

class ProductItem {
  final String id;
  final String sku;
  final String barcode;
  final String name;
  final String unit;
  final bool isIntegerUnit;
  final String? imageUrl;
  final String categoryName;
  final double? costPrice; // Загружается только если RLS разрешает
  final List<StockBalanceItem> balances;

  ProductItem({
    required this.id,
    required this.sku,
    required this.barcode,
    required this.name,
    required this.unit,
    required this.isIntegerUnit,
    this.imageUrl,
    required this.categoryName,
    this.costPrice,
    required this.balances,
  });

  double get totalQuantity =>
      balances.fold(0.0, (sum, b) => sum + b.quantity);

  double get totalMinStock =>
      balances.fold(0.0, (sum, b) => sum + b.minStock);

  bool get isOutOfStock => totalQuantity <= 0;
  bool get isLowStock => totalQuantity > 0 && totalQuantity < totalMinStock;
}

class StockBalanceItem {
  final String id;
  final String productId;
  final String warehouseId;
  final String warehouseName;
  final double quantity;
  final double minStock;
  final double safetyStock;
  final String? storageLocation;
  final int version;

  StockBalanceItem({
    required this.id,
    required this.productId,
    required this.warehouseId,
    required this.warehouseName,
    required this.quantity,
    required this.minStock,
    required this.safetyStock,
    this.storageLocation,
    required this.version,
  });
}

class PurchaseRecommendation {
  final String productId;
  final String sku;
  final String productName;
  final String unit;
  final double currentStock;
  final double avgDailyConsumption;
  final double safetyStock;
  final double expectedIncoming;
  final double recommendedQty;
  final double? lastCostPrice;

  PurchaseRecommendation({
    required this.productId,
    required this.sku,
    required this.productName,
    required this.unit,
    required this.currentStock,
    required this.avgDailyConsumption,
    required this.safetyStock,
    required this.expectedIncoming,
    required this.recommendedQty,
    this.lastCostPrice,
  });

  factory PurchaseRecommendation.fromJson(Map<String, dynamic> json) {
    return PurchaseRecommendation(
      productId: json['product_id'] as String,
      sku: json['sku'] as String,
      productName: json['product_name'] as String,
      unit: json['unit'] as String,
      currentStock: (json['current_stock'] as num).toDouble(),
      avgDailyConsumption: (json['avg_daily_consumption'] as num).toDouble(),
      safetyStock: (json['safety_stock'] as num).toDouble(),
      expectedIncoming: (json['expected_incoming'] as num).toDouble(),
      recommendedQty: (json['recommended_qty'] as num).toDouble(),
      lastCostPrice: (json['last_cost_price'] as num?)?.toDouble(),
    );
  }
}
