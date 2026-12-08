# StockControl — Умная система складского учёта

Кроссплатформенная система складского учёта (Android, Windows, Web) на единой кодовой базе Flutter + Supabase (PostgreSQL, Auth, Storage, Realtime, RLS, RPC) с автоматизированным CI/CD в GitHub Actions.

## Архитектура и база данных

```mermaid
erDiagram
    profiles ||--o{ stock_movements : creates
    warehouses ||--o{ stock_balances : stores
    products ||--o{ stock_balances : tracked_in
    products ||--|| product_costs : protected_cost
    suppliers ||--o{ purchase_orders : supplies
    purchase_orders ||--o{ purchase_items : contains
    requests ||--o{ request_items : contains
    inventory_sessions ||--o{ inventory_items : audits
```

## Запуск проекта

1. Примените SQL-миграции из `supabase/migrations/` в Supabase SQL Editor.
2. Наполните базу согласованными данными (12 пользователей, 100 товаров, 500 движений):
   ```bash
   dart run tool/seed_database.dart https://YOUR_PROJECT.supabase.co YOUR_SECRET_KEY
   ```
3. Запустите приложение с публичными ключами:
   ```bash
   flutter run -d chrome --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
   ```

## Тестовые учётные записи (пароль: `Password123!`)
* **Руководитель:** `director@stockcontrol.local`
* **Кладовщик:** `store1@stockcontrol.local`
* **Снабженец:** `buyer1@stockcontrol.local`
* **Сотрудник:** `emp1@stockcontrol.local`
