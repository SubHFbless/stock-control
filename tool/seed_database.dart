import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

void main(List<String> args) async {
  if (args.length < 2) {
    print('Ошибка: укажите SUPABASE_URL и SERVICE_ROLE_KEY аргументами!');
    return;
  }

  final supabaseUrl = args[0].replaceAll(RegExp(r'/$'), '');
  final secretKey = args[1];
  final uuid = const Uuid();
  final rnd = Random(42);

  final headers = {
    'apikey': secretKey,
    'Authorization': 'Bearer $secretKey',
    'Content-Type': 'application/json',
    'Prefer': 'return=representation',
  };

  Future<List<dynamic>> postRows(String table, List<Map<String, dynamic>> rows) async {
    final res = await http.post(
      Uri.parse('$supabaseUrl/rest/v1/$table'),
      headers: headers,
      body: jsonEncode(rows),
    );
    if (res.statusCode >= 300) {
      throw Exception('Ошибка вставки в $table (${res.statusCode}): ${res.body}');
    }
    return jsonDecode(res.body) as List<dynamic>;
  }

  print('=== 1. Проверка и создание 12 тестовых аккаунтов (Auth + Profiles) ===');
  final usersSpec = [
    {'email': 'director@stockcontrol.com', 'name': 'Алихан Сериков', 'role': 'manager', 'dept': 'Управление'},
    {'email': 'director2@stockcontrol.com', 'name': 'Елена Волкова', 'role': 'manager', 'dept': 'Финансы и аудит'},
    {'email': 'store1@stockcontrol.com', 'name': 'Дмитрий Ковалёв', 'role': 'storekeeper', 'dept': 'Склад №1 Центральный'},
    {'email': 'store2@stockcontrol.com', 'name': 'Арман Нурланов', 'role': 'storekeeper', 'dept': 'Склад №2 Строительный'},
    {'email': 'store3@stockcontrol.com', 'name': 'Сергей Морозов', 'role': 'storekeeper', 'dept': 'Склад №3 Сервис'},
    {'email': 'buyer1@stockcontrol.com', 'name': 'Марина Соколова', 'role': 'purchaser', 'dept': 'Отдел снабжения'},
    {'email': 'buyer2@stockcontrol.com', 'name': 'Тимур Жумабаев', 'role': 'purchaser', 'dept': 'Закупки и ВЭД'},
    {'email': 'emp1@stockcontrol.com', 'name': 'Игорь Лебедев', 'role': 'employee', 'dept': 'Монтажный участок'},
    {'email': 'emp2@stockcontrol.com', 'name': 'Айгуль Касымова', 'role': 'employee', 'dept': 'Сервисный центр'},
    {'email': 'emp3@stockcontrol.com', 'name': 'Павел Смирнов', 'role': 'employee', 'dept': 'Цех сборки'},
    {'email': 'emp4@stockcontrol.com', 'name': 'Наталья Орлова', 'role': 'employee', 'dept': 'Отдел эксплуатации'},
    {'email': 'emp5@stockcontrol.com', 'name': 'Руслан Ахметов', 'role': 'employee', 'dept': 'Выездная бригада'},
  ];

  final userIds = <String, List<String>>{
    'manager': [],
    'storekeeper': [],
    'purchaser': [],
    'employee': [],
  };

  for (final u in usersSpec) {
    final authRes = await http.post(
      Uri.parse('$supabaseUrl/auth/v1/admin/users'),
      headers: {
        'apikey': secretKey,
        'Authorization': 'Bearer $secretKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': u['email'],
        'password': 'Password123!',
        'email_confirm': true,
      }),
    );

    String uid;
    if (authRes.statusCode < 300) {
      uid = jsonDecode(authRes.body)['id'];
    } else {
      final listRes = await http.get(
        Uri.parse('$supabaseUrl/auth/v1/admin/users'),
        headers: {
          'apikey': secretKey,
          'Authorization': 'Bearer $secretKey',
        },
      );
      if (listRes.statusCode >= 300) {
        throw Exception('Ошибка Auth API (${authRes.statusCode}): ${authRes.body} | List (${listRes.statusCode}): ${listRes.body}');
      }
      final decoded = jsonDecode(listRes.body);
      final usersList = (decoded['users'] as List?) ?? [];
      final existing = usersList.where((x) => x['email'] == u['email']).firstOrNull;
      if (existing == null) {
        throw Exception('Не удалось создать ${u['email']}: ${authRes.body}');
      }
      uid = existing['id'];
    }

    final profRes = await http.post(
      Uri.parse('$supabaseUrl/rest/v1/profiles'),
      headers: {...headers, 'Prefer': 'resolution=merge-duplicates'},
      body: jsonEncode([
        {
          'id': uid,
          'full_name': u['name'],
          'role': u['role'],
          'department': u['dept'],
        }
      ]),
    );
    if (profRes.statusCode >= 300) {
      throw Exception('Ошибка создания профиля (${profRes.statusCode}): ${profRes.body}');
    }
    userIds[u['role']!]!.add(uid);
  }
  print('12 аккаунтов готовы (пароль для всех: Password123!)');

  print('=== 2. Создание 3 складов и 8 категорий ===');
  final warehouses = await postRows('warehouses', [
    {'id': uuid.v4(), 'name': 'Склад №1 — Центральный хаб', 'address': 'ул. Промышленная, 14'},
    {'id': uuid.v4(), 'name': 'Склад №2 — Строительный терминал', 'address': 'пр. Северный, 88'},
    {'id': uuid.v4(), 'name': 'Склад №3 — Сервисный участок', 'address': 'ул. Инженерная, 5'},
  ]);

  final categoryNames = [
    {'name': 'Кабельная продукция', 'icon_name': 'cable'},
    {'name': 'Электроинструмент', 'icon_name': 'handyman'},
    {'name': 'Крепёж и метизы', 'icon_name': 'hardware'},
    {'name': 'Автоматика и щиты', 'icon_name': 'electrical_services'},
    {'name': 'Расходные материалы', 'icon_name': 'layers'},
    {'name': 'Сетевое оборудование', 'icon_name': 'router'},
    {'name': 'Средства защиты (СИЗ)', 'icon_name': 'health_and_safety'},
    {'name': 'Освещение и LED', 'icon_name': 'lightbulb'},
  ];
  final categories = await postRows(
    'categories',
    categoryNames.map((c) => {'id': uuid.v4(), ...c}).toList(),
  );

  print('=== 3. Создание 100 уникальных товаров (30 с фото) и закупочных цен ===');
  final baseItems = [
    'Кабель ВВГнг-LS 3x2.5', 'Кабель UTP Cat.6 бухта', 'Автомат выключатель 16А',
    'Автомат выключатель 25А', 'УЗО 40А 30мА тип А', 'Перфоратор SDS-Plus 800Вт',
    'Шуруповёрт аккумуляторный 18В', 'Дюбель-гвоздь 6x40 уп.', 'Саморез по металлу 3.5x25',
    'Щит распределительный 24 мод.', 'Светильник LED панельный 36Вт', 'Прожектор уличный 50Вт',
    'Коммутатор PoE 8 портов', 'Патч-корд RJ45 2м', 'Каска защитная белая',
    'Перчатки нитриловые усиленные', 'Очки защитные закрытые', 'Диск отрезной по металлу 125мм',
    'Бур по бетону 8x160мм', 'Гофра ПВХ 20мм с протяжкой', 'Клеммник WAGO 3-конт.',
    'Изолента ПВХ синяя 20м', 'Стяжка кабельная 200x4.8', 'Бокс монтажный IP65',
    'Розетка двойная с заземлением'
  ];

  final products = <Map<String, dynamic>>[];
  final costs = <Map<String, dynamic>>[];

  for (int i = 0; i < 100; i++) {
    final pid = uuid.v4();
    final cat = categories[i % categories.length];
    final baseName = baseItems[i % baseItems.length];
    final variant = (i ~/ baseItems.length) + 1;
    final isMeter = i % 10 == 0;
    final sku = 'SC-${(1000 + i)}';
    final barcode = '460700${(100000 + i)}';
    final imageUrl = i < 30 ? 'https://picsum.photos/seed/stock_$i/400/300' : null;

    products.add({
      'id': pid,
      'sku': sku,
      'barcode': barcode,
      'name': '$baseName (Мод. $variant)',
      'category_id': cat['id'],
      'unit': isMeter ? 'м' : 'шт.',
      'is_integer_unit': !isMeter,
      'image_url': imageUrl,
    });

    costs.add({
      'product_id': pid,
      'cost_price': (450 + rnd.nextInt(28000)).toDouble(),
      'updated_by': userIds['purchaser']!.first,
    });
  }
  await postRows('products', products);
  await postRows('product_costs', costs);

  print('=== 4. Создание 12 поставщиков и 25 закупок (100 позиций) ===');
  final suppliers = await postRows(
    'suppliers',
    List.generate(
      12,
      (i) => {
        'id': uuid.v4(),
        'name': 'ТОО «ПромСнаб-Партнёр ${i + 1}»',
        'contact_person': 'Менеджер Отдела ${i + 1}',
        'phone': '+7 (701) 555-01-${i.toString().padLeft(2, '0')}',
        'email': 'sales${i + 1}@promsnab.kz',
        'lead_time_days': 3 + (i % 7),
      },
    ),
  );

  final poStatuses = ['received', 'received', 'ordered', 'partially_received', 'draft'];
  final purchaseOrders = <Map<String, dynamic>>[];
  final purchaseItems = <Map<String, dynamic>>[];

  for (int i = 0; i < 25; i++) {
    final poId = uuid.v4();
    final status = poStatuses[i % poStatuses.length];
    final wh = warehouses[i % warehouses.length];
    purchaseOrders.add({
      'id': poId,
      'order_number': 'PO-2026-${(100 + i)}',
      'supplier_id': suppliers[i % suppliers.length]['id'],
      'warehouse_id': wh['id'],
      'status': status,
      'expected_date': DateTime.now().add(Duration(days: (i % 10) - 3)).toIso8601String().split('T').first,
      'created_by': userIds['purchaser']![i % userIds['purchaser']!.length],
    });

    for (int j = 0; j < 4; j++) {
      final prod = products[(i * 4 + j) % products.length];
      final ordered = 20 + rnd.nextInt(40);
      final received = status == 'received'
          ? ordered
          : (status == 'partially_received' ? (ordered ~/ 2) : 0);
      purchaseItems.add({
        'id': uuid.v4(),
        'purchase_order_id': poId,
        'product_id': prod['id'],
        'ordered_qty': ordered,
        'received_qty': received,
        'unit_price': costs[(i * 4 + j) % costs.length]['cost_price'],
      });
    }
  }
  await postRows('purchase_orders', purchaseOrders);
  await postRows('purchase_items', purchaseItems);

  print('=== 5. Генерация 180 остатков и 500 движений за 60 дней ===');
  final balanceMap = <String, Map<String, dynamic>>{};
  int pairCount = 0;
  for (int i = 0; i < 100 && pairCount < 180; i++) {
    final whCount = (i < 80) ? 2 : 1;
    for (int w = 0; w < whCount && pairCount < 180; w++) {
      final wh = warehouses[(i + w) % warehouses.length];
      final key = '${products[i]['id']}_${wh['id']}';
      double qty;
      double minStock = 15;
      if (pairCount < 7) {
        qty = 0;
      } else if (pairCount < 22) {
        qty = (2 + rnd.nextInt(8)).toDouble();
      } else {
        qty = (30 + rnd.nextInt(140)).toDouble();
      }
      balanceMap[key] = {
        'id': uuid.v4(),
        'product_id': products[i]['id'],
        'warehouse_id': wh['id'],
        'quantity': qty,
        'min_stock': minStock,
        'safety_stock': 10,
        'storage_location': 'Секция ${String.fromCharCode(65 + (pairCount % 6))}-${1 + (pairCount % 20)}',
        'version': 1,
      };
      pairCount++;
    }
  }

  final movements = <Map<String, dynamic>>[];
  final keys = balanceMap.keys.toList();

  for (int m = 0; m < 500; m++) {
    final key = keys[m % keys.length];
    final bal = balanceMap[key]!;
    final daysAgo = rnd.nextInt(60);
    final createdAt = DateTime.now().subtract(Duration(days: daysAgo, hours: rnd.nextInt(23))).toUtc().toIso8601String();
    final actor = userIds['storekeeper']![m % userIds['storekeeper']!.length];

    if (m % 3 == 0 || (bal['quantity'] as double) < 10) {
      final qty = (5 + rnd.nextInt(15)).toDouble();
      bal['quantity'] = (bal['quantity'] as double) + qty;
      movements.add({
        'id': uuid.v4(),
        'operation_id': uuid.v4(),
        'type': 'receipt',
        'product_id': bal['product_id'],
        'from_warehouse_id': null,
        'to_warehouse_id': bal['warehouse_id'],
        'quantity': qty,
        'reason': 'Поступление по накладной №${1000 + m}',
        'recipient_name': null,
        'created_by': actor,
        'created_at': createdAt,
      });
    } else if (m % 5 == 0) {
      final qty = (1 + rnd.nextInt(3)).toDouble();
      bal['quantity'] = (bal['quantity'] as double) - qty;
      movements.add({
        'id': uuid.v4(),
        'operation_id': uuid.v4(),
        'type': 'write_off',
        'product_id': bal['product_id'],
        'from_warehouse_id': bal['warehouse_id'],
        'to_warehouse_id': null,
        'quantity': qty,
        'reason': 'Повреждение упаковки / брак при монтаже',
        'recipient_name': null,
        'created_by': actor,
        'created_at': createdAt,
      });
    } else {
      final qty = (2 + rnd.nextInt(6)).toDouble();
      bal['quantity'] = (bal['quantity'] as double) - qty;
      movements.add({
        'id': uuid.v4(),
        'operation_id': uuid.v4(),
        'type': 'issue',
        'product_id': bal['product_id'],
        'from_warehouse_id': bal['warehouse_id'],
        'to_warehouse_id': null,
        'quantity': qty,
        'reason': 'Выдача в производство',
        'recipient_name': 'Бригада №${1 + (m % 5)}',
        'created_by': actor,
        'created_at': createdAt,
      });
    }
  }

  await postRows('stock_balances', balanceMap.values.toList());
  for (int i = 0; i < movements.length; i += 100) {
    await postRows('stock_movements', movements.sublist(i, i + 100));
  }

  print('=== 6. Создание 30 заявок сотрудников ===');
  final reqStatuses = ['new', 'approved', 'issued', 'rejected'];
  final requests = <Map<String, dynamic>>[];
  final requestItems = <Map<String, dynamic>>[];

  for (int r = 0; r < 30; r++) {
    final reqId = uuid.v4();
    final st = reqStatuses[r % reqStatuses.length];
    requests.add({
      'id': reqId,
      'request_number': 'REQ-2026-${(200 + r)}',
      'warehouse_id': warehouses[r % warehouses.length]['id'],
      'requester_id': userIds['employee']![r % userIds['employee']!.length],
      'status': st,
      'comment': 'Материалы для объекта №${10 + r}',
      'approved_by': st == 'new' ? null : userIds['manager']!.first,
    });

    for (int k = 0; k < 2; k++) {
      requestItems.add({
        'id': uuid.v4(),
        'request_id': reqId,
        'product_id': products[(r * 2 + k) % products.length]['id'],
        'quantity': (2 + rnd.nextInt(5)).toDouble(),
      });
    }
  }
  await postRows('requests', requests);
  await postRows('request_items', requestItems);

  print('=== 7. Создание 6 сессий инвентаризации ===');
  for (int s = 0; s < 6; s++) {
    final sessId = uuid.v4();
    final wh = warehouses[s % warehouses.length];
    final isApproved = s < 4;
    await postRows('inventory_sessions', [
      {
        'id': sessId,
        'warehouse_id': wh['id'],
        'status': isApproved ? 'approved' : 'pending_approval',
        'created_by': userIds['storekeeper']![s % userIds['storekeeper']!.length],
        'approved_by': isApproved ? userIds['manager']!.first : null,
      }
    ]);

    final whBalances = balanceMap.values.where((b) => b['warehouse_id'] == wh['id']).take(11).toList();
    final invItems = <Map<String, dynamic>>[];
    for (int idx = 0; idx < whBalances.length; idx++) {
      final b = whBalances[idx];
      final sysQty = (b['quantity'] as double);
      final delta = (idx % 3 == 0) ? -1.0 : ((idx % 4 == 0) ? 2.0 : 0.0);
      final actQty = max(0.0, sysQty + delta);
      invItems.add({
        'id': uuid.v4(),
        'session_id': sessId,
        'product_id': b['product_id'],
        'system_qty': sysQty,
        'actual_qty': actQty,
        'snapshot_version': b['version'],
      });
    }
    await postRows('inventory_items', invItems);
  }

  print('ГОТОВО! База полностью наполнена согласованными данными.');
}
