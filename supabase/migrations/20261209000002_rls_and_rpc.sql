-- RLS, RPC и Realtime
CREATE OR REPLACE FUNCTION get_my_role()
RETURNS user_role LANGUAGE sql STABLE SECURITY DEFINER AS $$
  SELECT role FROM profiles WHERE id = auth.uid();
$$;

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE warehouses ENABLE ROW LEVEL SECURITY;
ALTER TABLE warehouse_access ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_costs ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_balances ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE request_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventory_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventory_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_log ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Profiles viewable by authenticated" ON profiles FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can update own name only" ON profiles FOR UPDATE TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid() AND role = (SELECT role FROM profiles WHERE id = auth.uid()));

CREATE POLICY "Costs visible to manager and purchaser" ON product_costs FOR SELECT TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser'));
CREATE POLICY "Costs editable by manager and purchaser" ON product_costs FOR ALL TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser'));

CREATE POLICY "Read warehouses" ON warehouses FOR SELECT TO authenticated USING (true);
CREATE POLICY "Read warehouse_access" ON warehouse_access FOR SELECT TO authenticated USING (true);
CREATE POLICY "Read categories" ON categories FOR SELECT TO authenticated USING (true);
CREATE POLICY "Read products" ON products FOR SELECT TO authenticated USING (true);
CREATE POLICY "Manage products" ON products FOR ALL TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser', 'storekeeper'));
CREATE POLICY "Read balances" ON stock_balances FOR SELECT TO authenticated USING (true);
CREATE POLICY "Read movements" ON stock_movements FOR SELECT TO authenticated USING (true);

CREATE POLICY "Read suppliers" ON suppliers FOR SELECT TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser', 'storekeeper'));
CREATE POLICY "Manage suppliers" ON suppliers FOR ALL TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser'));

CREATE POLICY "Read purchase_orders" ON purchase_orders FOR SELECT TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser', 'storekeeper'));
CREATE POLICY "Manage purchase_orders" ON purchase_orders FOR ALL TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser'));

CREATE POLICY "Read purchase_items" ON purchase_items FOR SELECT TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser', 'storekeeper'));
CREATE POLICY "Manage purchase_items" ON purchase_items FOR ALL TO authenticated
  USING (get_my_role() IN ('manager', 'purchaser'));

CREATE POLICY "Requests visibility" ON requests FOR SELECT TO authenticated
  USING (requester_id = auth.uid() OR get_my_role() IN ('manager', 'storekeeper', 'purchaser'));
CREATE POLICY "Employees create requests" ON requests FOR INSERT TO authenticated
  WITH CHECK (requester_id = auth.uid());
CREATE POLICY "Staff update requests" ON requests FOR UPDATE TO authenticated
  USING (get_my_role() IN ('manager', 'storekeeper'));

CREATE POLICY "Request items visibility" ON request_items FOR SELECT TO authenticated
  USING (EXISTS (
    SELECT 1 FROM requests r WHERE r.id = request_id
    AND (r.requester_id = auth.uid() OR get_my_role() IN ('manager', 'storekeeper', 'purchaser'))
  ));
CREATE POLICY "Employees insert request items" ON request_items FOR INSERT TO authenticated
  WITH CHECK (EXISTS (
    SELECT 1 FROM requests r WHERE r.id = request_id AND r.requester_id = auth.uid()
  ));

CREATE POLICY "Read inventory" ON inventory_sessions FOR SELECT TO authenticated
  USING (get_my_role() IN ('manager', 'storekeeper'));
CREATE POLICY "Manage inventory" ON inventory_sessions FOR ALL TO authenticated
  USING (get_my_role() IN ('manager', 'storekeeper'));
CREATE POLICY "Read inventory items" ON inventory_items FOR SELECT TO authenticated
  USING (get_my_role() IN ('manager', 'storekeeper'));
CREATE POLICY "Manage inventory items" ON inventory_items FOR ALL TO authenticated
  USING (get_my_role() IN ('manager', 'storekeeper'));
CREATE POLICY "Read audit" ON audit_log FOR SELECT TO authenticated
  USING (get_my_role() = 'manager');

CREATE POLICY "Authenticated upload to storage" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id IN ('product-images', 'documents'));
CREATE POLICY "Authenticated read storage" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id IN ('product-images', 'documents'));
