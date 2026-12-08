import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stock_control/core/theme.dart';
import 'package:stock_control/models/models.dart';
import 'package:stock_control/screens/dashboard_view.dart';
import 'package:stock_control/services/purchase_calculator.dart';

void main() {
  group('Алгоритм расчёта закупок и проверка остатков', () {
    test('Тест 1: Расчёт закупки из примера ТЗ (84 + 10 - 35 - 20 = 39)', () {
      final qty = PurchaseCalculator.calculateRecommendedQty(
        avgDailyConsumption: 12,
        periodDays: 7,
        safetyStock: 10,
        currentStock: 35,
        expectedIncoming: 20,
        isIntegerUnit: true,
      );
      expect(qty, 39);
    });

    test('Тест 2: Округление вверх для штучного товара', () {
      final qty = PurchaseCalculator.calculateRecommendedQty(
        avgDailyConsumption: 1.2,
        periodDays: 7,
        safetyStock: 2,
        currentStock: 5,
        expectedIncoming: 0,
        isIntegerUnit: true,
      );
      // 1.2 * 7 + 2 - 5 = 5.4 -> ceil = 6
      expect(qty, 6);
    });

    test('Тест 3: Отрицательная рекомендация возвращается как 0', () {
      final qty = PurchaseCalculator.calculateRecommendedQty(
        avgDailyConsumption: 2,
        periodDays: 7,
        safetyStock: 5,
        currentStock: 50,
        expectedIncoming: 10,
        isIntegerUnit: true,
      );
      expect(qty, 0);
    });

    test('Тест 4: Запрет отрицательного остатка при одновременном списании', () {
      expect(
        PurchaseCalculator.canWithdraw(currentStock: 10, requestedQty: 7),
        isTrue,
      );
      expect(
        PurchaseCalculator.canWithdraw(currentStock: 3, requestedQty: 7),
        isFalse,
      );
    });

    test('Тест 5: Маппинг ролей безопасности', () {
      expect(UserRole.fromCode('manager'), UserRole.manager);
      expect(UserRole.fromCode('storekeeper'), UserRole.storekeeper);
      expect(UserRole.fromCode('purchaser'), UserRole.purchaser);
      expect(UserRole.fromCode('unknown'), UserRole.employee);
    });
  });

  testWidgets('Тест 6: Рендеринг Dashboard руководителя без ошибок',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: DashboardView(
            products: [],
            warehouses: [],
            movements: [],
            canSeeCosts: true,
          ),
        ),
      ),
    );
    expect(find.text('Оперативная сводка склада'), findsOneWidget);
    expect(find.text('Стоимость запасов'), findsOneWidget);
  });
}
