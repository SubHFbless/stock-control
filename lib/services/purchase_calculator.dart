import 'dart:math';

/// Чистая бизнес-логика расчёта закупки (покрывается модульными тестами)
class PurchaseCalculator {
  static double calculateRecommendedQty({
    required double avgDailyConsumption,
    required int periodDays,
    required double safetyStock,
    required double currentStock,
    required double expectedIncoming,
    required bool isIntegerUnit,
  }) {
    final raw = max(
      0.0,
      avgDailyConsumption * periodDays +
          safetyStock -
          currentStock -
          expectedIncoming,
    );
    if (isIntegerUnit) {
      return raw.ceilToDouble();
    }
    return double.parse(raw.toStringAsFixed(2));
  }

  static bool canWithdraw({
    required double currentStock,
    required double requestedQty,
  }) {
    if (requestedQty <= 0) return false;
    return currentStock >= requestedQty;
  }
}
