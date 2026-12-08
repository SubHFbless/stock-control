-- 1. Расширения и перечисления (ENUM)
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TYPE user_role AS ENUM ('manager', 'storekeeper', 'purchaser', 'employee');
CREATE TYPE movement_type AS ENUM ('receipt', 'issue', 'write_off', 'return', 'transfer', 'adjustment');
CREATE TYPE request_status AS ENUM ('new', 'approved', 'rejected', 'issued');
CREATE TYPE purchase_status AS ENUM ('draft', 'ordered', 'partially_received', 'received', 'cancelled');
CREATE TYPE inventory_status AS ENUM ('in_progress', 'pending_approval', 'approved', 'rejected');

CREATE TABLE profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    role user_role NOT NULL DEFAULT 'employee',
    department TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE warehouses (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL,
    address TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE warehouse_access (
    user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
    warehouse_id UUID REFERENCES warehouses(id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, warehouse_id)
);

CREATE TABLE categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL UNIQUE,
    icon_name TEXT NOT NULL DEFAULT 'inventory_2'
);

CREATE TABLE products (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    sku TEXT NOT NULL UNIQUE,
    barcode TEXT NOT NULL UNIQUE,
    name TEXT NOT NULL,
    category_id UUID NOT NULL REFERENCES categories(id),
    unit TEXT NOT NULL DEFAULT 'шт.',
    is_integer_unit BOOLEAN NOT NULL DEFAULT TRUE,
    image_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE product_costs (
    product_id UUID PRIMARY KEY REFERENCES products(id) ON DELETE CASCADE,
    cost_price NUMERIC(12, 2) NOT NULL CHECK (cost_price >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID REFERENCES profiles(id)
);

CREATE TABLE stock_balances (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    warehouse_id UUID NOT NULL REFERENCES warehouses(id) ON DELETE CASCADE,
    quantity NUMERIC(12, 3) NOT NULL DEFAULT 0 CHECK (quantity >= 0),
    min_stock NUMERIC(12, 3) NOT NULL DEFAULT 0 CHECK (min_stock >= 0),
    safety_stock NUMERIC(12, 3) NOT NULL DEFAULT 0 CHECK (safety_stock >= 0),
    storage_location TEXT,
    version INT NOT NULL DEFAULT 1,
    UNIQUE (product_id, warehouse_id)
);

CREATE TABLE stock_movements (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    operation_id UUID NOT NULL UNIQUE,
    type movement_type NOT NULL,
    product_id UUID NOT NULL REFERENCES products(id),
    from_warehouse_id UUID REFERENCES warehouses(id),
    to_warehouse_id UUID REFERENCES warehouses(id),
    quantity NUMERIC(12, 3) NOT NULL CHECK (quantity > 0),
    reason TEXT,
    recipient_name TEXT,
    document_url TEXT,
    related_movement_id UUID REFERENCES stock_movements(id),
    related_request_id UUID,
    related_purchase_id UUID,
    created_by UUID NOT NULL REFERENCES profiles(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE suppliers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL,
    contact_person TEXT,
    phone TEXT,
    email TEXT,
    lead_time_days INT NOT NULL DEFAULT 7 CHECK (lead_time_days > 0)
);

CREATE TABLE purchase_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_number TEXT NOT NULL UNIQUE,
    supplier_id UUID NOT NULL REFERENCES suppliers(id),
    warehouse_id UUID NOT NULL REFERENCES warehouses(id),
    status purchase_status NOT NULL DEFAULT 'draft',
    expected_date DATE,
    created_by UUID NOT NULL REFERENCES profiles(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE purchase_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    purchase_order_id UUID NOT NULL REFERENCES purchase_orders(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id),
    ordered_qty NUMERIC(12, 3) NOT NULL CHECK (ordered_qty > 0),
    received_qty NUMERIC(12, 3) NOT NULL DEFAULT 0 CHECK (received_qty >= 0),
    unit_price NUMERIC(12, 2) NOT NULL CHECK (unit_price >= 0)
);

CREATE TABLE requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_number TEXT NOT NULL UNIQUE,
    warehouse_id UUID NOT NULL REFERENCES warehouses(id),
    requester_id UUID NOT NULL REFERENCES profiles(id),
    status request_status NOT NULL DEFAULT 'new',
    comment TEXT,
    approved_by UUID REFERENCES profiles(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE request_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    request_id UUID NOT NULL REFERENCES requests(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id),
    quantity NUMERIC(12, 3) NOT NULL CHECK (quantity > 0)
);

CREATE TABLE inventory_sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    warehouse_id UUID NOT NULL REFERENCES warehouses(id),
    status inventory_status NOT NULL DEFAULT 'in_progress',
    created_by UUID NOT NULL REFERENCES profiles(id),
    approved_by UUID REFERENCES profiles(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    approved_at TIMESTAMPTZ
);

CREATE TABLE inventory_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    session_id UUID NOT NULL REFERENCES inventory_sessions(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id),
    system_qty NUMERIC(12, 3) NOT NULL,
    actual_qty NUMERIC(12, 3) NOT NULL CHECK (actual_qty >= 0),
    snapshot_version INT NOT NULL
);

CREATE TABLE audit_log (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES profiles(id),
    action TEXT NOT NULL,
    entity_table TEXT NOT NULL,
    entity_id UUID,
    details JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_movements_product_date ON stock_movements(product_id, created_at DESC);
CREATE INDEX idx_movements_type_date ON stock_movements(type, created_at DESC);
CREATE INDEX idx_balances_warehouse ON stock_balances(warehouse_id);
CREATE INDEX idx_requests_status ON requests(status, requester_id);
CREATE INDEX idx_po_status ON purchase_orders(status);
