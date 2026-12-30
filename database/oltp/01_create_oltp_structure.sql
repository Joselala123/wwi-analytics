-- Wide World Importers | PostgreSQL source database
-- Run the whole file in neondb, before importing any data.
-- Scope: the six operational tables and columns used for sales and delivery.
-- Names use snake_case. Preserve the original integer IDs during migration.
-- Reruns leave existing objects intact. IF NOT EXISTS does not repair schema drift.

BEGIN;

-- Stop before creating anything if this session is pointed at another database.
DO $guard$
BEGIN
    IF current_database() <> 'neondb' THEN
        RAISE EXCEPTION 'Expected neondb, connected to %', current_database();
    END IF;
END;
$guard$;

CREATE SCHEMA IF NOT EXISTS sales;
CREATE SCHEMA IF NOT EXISTS warehouse;

-- 1. Master data. A customer may be billed through another customer account.
-- Defer the self-reference so a batch can contain parents after their children.
CREATE TABLE IF NOT EXISTS sales.customers (
    customer_id       integer PRIMARY KEY,
    customer_name     varchar(100) NOT NULL,
    bill_to_customer_id integer NOT NULL
        REFERENCES sales.customers (customer_id) DEFERRABLE INITIALLY DEFERRED,
    account_opened_date date NOT NULL,
    valid_from        timestamp(6) NOT NULL,
    valid_to          timestamp(6) NOT NULL
);

-- "warehouse" is the inventory schema in WWI. The analytics database is separate.
CREATE TABLE IF NOT EXISTS warehouse.stock_items (
    stock_item_id     integer PRIMARY KEY,
    stock_item_name   varchar(100) NOT NULL,
    brand             varchar(50),
    size              varchar(20),
    is_chiller_stock  boolean NOT NULL,
    tax_rate          numeric(18,3) NOT NULL,
    unit_price        numeric(18,2) NOT NULL,
    valid_from        timestamp(6) NOT NULL,
    valid_to          timestamp(6) NOT NULL
);

-- 2. Orders record what was requested. One order can have many lines.
CREATE TABLE IF NOT EXISTS sales.orders (
    order_id                integer PRIMARY KEY,
    customer_id             integer NOT NULL REFERENCES sales.customers (customer_id),
    backorder_order_id      integer REFERENCES sales.orders (order_id)
                            DEFERRABLE INITIALLY DEFERRED,
    order_date              date NOT NULL,
    expected_delivery_date  date NOT NULL,
    picking_completed_when  timestamp(6),
    last_edited_when        timestamp(6) NOT NULL
);

CREATE TABLE IF NOT EXISTS sales.order_lines (
    order_line_id          integer PRIMARY KEY,
    order_id               integer NOT NULL REFERENCES sales.orders (order_id), 
    stock_item_id          integer NOT NULL REFERENCES warehouse.stock_items (stock_item_id),
    description            varchar(100) NOT NULL,
    quantity               integer NOT NULL,
    unit_price             numeric(18,2),
    tax_rate               numeric(18,3) NOT NULL,
    picked_quantity        integer NOT NULL,
    picking_completed_when timestamp(6),
    last_edited_when       timestamp(6) NOT NULL
);

-- 3. Invoices record what was billed. Preserve invoices without a linked order.
-- WWI derives ConfirmedDeliveryTime from ReturnedDeliveryData. In this subset,
-- copy the calculated value at import and update it with the JSON on simulation.
-- SQL Server datetime2(7) loses its seventh fractional digit in PostgreSQL.
CREATE TABLE IF NOT EXISTS sales.invoices (
    invoice_id              integer PRIMARY KEY,
    customer_id             integer NOT NULL REFERENCES sales.customers (customer_id),
    bill_to_customer_id     integer NOT NULL REFERENCES sales.customers (customer_id),
    order_id                integer REFERENCES sales.orders (order_id),
    invoice_date            date NOT NULL,
    is_credit_note          boolean NOT NULL,
    returned_delivery_data  text,
    confirmed_delivery_time timestamp(6),
    last_edited_when        timestamp(6) NOT NULL
);

-- Use the actual billed prices for historical analysis. Extended price includes tax.
CREATE TABLE IF NOT EXISTS sales.invoice_lines (
    invoice_line_id  integer PRIMARY KEY,
    invoice_id       integer NOT NULL REFERENCES sales.invoices (invoice_id),
    stock_item_id    integer NOT NULL REFERENCES warehouse.stock_items (stock_item_id),
    description      varchar(100) NOT NULL,
    quantity         integer NOT NULL,
    unit_price       numeric(18,2),
    tax_rate         numeric(18,3) NOT NULL,
    tax_amount       numeric(18,2) NOT NULL,
    line_profit      numeric(18,2) NOT NULL,
    extended_price   numeric(18,2) NOT NULL,
    last_edited_when timestamp(6) NOT NULL
);

-- 4. Index common lookups from customers to orders, orders to invoices,
-- and each header to its lines. Primary keys already have indexes.
CREATE INDEX IF NOT EXISTS orders_customer_id_idx ON sales.orders (customer_id);
CREATE INDEX IF NOT EXISTS order_lines_order_id_idx ON sales.order_lines (order_id);
CREATE INDEX IF NOT EXISTS invoices_order_id_idx ON sales.invoices (order_id);
CREATE INDEX IF NOT EXISTS invoice_lines_invoice_id_idx ON sales.invoice_lines (invoice_id);

COMMIT;

-- 5. Expected: six rows, one primary key per row, ten foreign keys in total.
SELECT t.table_schema, t.table_name,
       count(*) FILTER (WHERE c.constraint_type = 'PRIMARY KEY') AS primary_keys,
       count(*) FILTER (WHERE c.constraint_type = 'FOREIGN KEY') AS foreign_keys
FROM information_schema.tables AS t
LEFT JOIN information_schema.table_constraints AS c
       USING (table_catalog, table_schema, table_name)
WHERE (t.table_schema, t.table_name) IN (
    ('sales', 'customers'), ('warehouse', 'stock_items'),
    ('sales', 'orders'), ('sales', 'order_lines'),
    ('sales', 'invoices'), ('sales', 'invoice_lines')
)
AND t.table_type = 'BASE TABLE'
GROUP BY t.table_schema, t.table_name
ORDER BY t.table_schema, t.table_name;
