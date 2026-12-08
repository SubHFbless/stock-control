import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/warehouse_service.dart';
import 'catalog_operations_view.dart';
import 'dashboard_view.dart';
import 'purchasing_view.dart';
import 'requests_inventory_view.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _service = WarehouseService(Supabase.instance.client);
  UserProfile? _profile;
  List<WarehouseModel> _warehouses = [];
  List<ProductItem> _products = [];
  List<Map<String, dynamic>> _movements = [];
  bool _loading = true;
  String? _error;
  int _selectedIndex = 0;
  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _initAll();
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    _realtimeChannel = Supabase.instance.client
        .channel('stock_live_updates')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'stock_balances',
          callback: (_) => _reloadDataSilently(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'stock_movements',
          callback: (_) => _reloadDataSilently(),
        )
        .subscribe();
  }

  Future<void> _reloadDataSilently() async {
    if (_profile == null) return;
    final canCosts = _profile!.role == UserRole.manager ||
        _profile!.role == UserRole.purchaser;
    try {
      final prods =
          await _service.getProductsWithBalances(canSeeCosts: canCosts);
      final movs = await _service.getRecentMovements();
      if (mounted) {
        setState(() {
          _products = prods;
          _movements = movs;
        });
      }
    } catch (_) {}
  }

  Future<void> _initAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _service.getCurrentProfile();
      final canCosts = profile?.role == UserRole.manager ||
          profile?.role == UserRole.purchaser;
      final whs = await _service.getWarehouses();
      final prods =
          await _service.getProductsWithBalances(canSeeCosts: canCosts);
      final movs = await _service.getRecentMovements();

      if (mounted) {
        setState(() {
          _profile = profile;
          _warehouses = whs;
          _products = prods;
          _movements = movs;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Ошибка загрузки данных: $e';
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null || _profile == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'Профиль не найден'),
              const SizedBox(height: 12),
              FilledButton(onPressed: _initAll, child: const Text('Повторить')),
            ],
          ),
        ),
      );
    }

    final role = _profile!.role;
    final canCosts = role == UserRole.manager || role == UserRole.purchaser;

    final destinations = <NavigationDestination>[
      const NavigationDestination(
          icon: Icon(Icons.dashboard_outlined), label: 'Сводка'),
      const NavigationDestination(
          icon: Icon(Icons.inventory_2_outlined), label: 'Склад'),
      if (role == UserRole.manager || role == UserRole.purchaser)
        const NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined), label: 'Закупки'),
      const NavigationDestination(
          icon: Icon(Icons.assignment_outlined), label: 'Заявки'),
    ];

    final pages = <Widget>[
      DashboardView(
        products: _products,
        warehouses: _warehouses,
        movements: _movements,
        canSeeCosts: canCosts,
      ),
      CatalogOperationsView(
        products: _products,
        warehouses: _warehouses,
        role: role,
        service: _service,
        onRefresh: _reloadDataSilently,
      ),
      if (role == UserRole.manager || role == UserRole.purchaser)
        PurchasingView(
          service: _service,
          warehouses: _warehouses,
          onRefresh: _reloadDataSilently,
        ),
      RequestsAndInventoryView(
        service: _service,
        role: role,
        products: _products,
        warehouses: _warehouses,
        onRefresh: _reloadDataSilently,
      ),
    ];

    if (_selectedIndex >= pages.length) _selectedIndex = 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                const Icon(Icons.inventory_2_rounded, color: AppTheme.primary),
                const SizedBox(width: 8),
                const Text('StockControl',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: 12),
                Chip(
                  label: Text('${_profile!.fullName} • ${role.label}',
                      style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Обновить',
                onPressed: _reloadDataSilently,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Выйти',
                onPressed: () => Supabase.instance.client.auth.signOut(),
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          body: Row(
            children: [
              if (isWide)
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: destinations
                      .map((d) => NavigationRailDestination(
                            icon: d.icon,
                            label: Text(d.label),
                          ))
                      .toList(),
                ),
              Expanded(child: pages[_selectedIndex]),
            ],
          ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
                  destinations: destinations,
                ),
        );
      },
    );
  }
}
