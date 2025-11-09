-- ============================================
-- Таблицы
-- ============================================

CREATE TABLE customers (
    id          bigserial PRIMARY KEY,
    full_name   text        NOT NULL,
    email       text        NOT NULL UNIQUE,
    country     text        NOT NULL,
    city        text        NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE products (
    id          bigserial PRIMARY KEY,
    name        text        NOT NULL,
    category    text        NOT NULL,
    price       numeric(10,2) NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE orders (
    id              bigserial PRIMARY KEY,
    customer_id     bigint      NOT NULL REFERENCES customers(id),
    status          text        NOT NULL,
    created_at      timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE order_items (
    id              bigserial PRIMARY KEY,
    order_id        bigint      NOT NULL REFERENCES orders(id),
    product_id      bigint      NOT NULL REFERENCES products(id),
    quantity        int         NOT NULL,
    price           numeric(10,2) NOT NULL
);

-- ============================================
-- Индексы
-- ============================================

-- Поиск клиентов по стране/городу
CREATE INDEX idx_customers_country_city
    ON customers (country, city);

-- Поиск товаров по категории/цене
CREATE INDEX idx_products_category_price
    ON products (category, price);

-- Частые выборки заказов по клиенту и дате
CREATE INDEX idx_orders_customer_created_at
    ON orders (customer_id, created_at);

-- Частые выборки по статусу
CREATE INDEX idx_orders_status_open
    ON orders (status, created_at)
    WHERE status IN ('new', 'processing', 'paid');

-- Индексы для order_items
CREATE INDEX idx_order_items_order_id
    ON order_items (order_id);

CREATE INDEX idx_order_items_product_id
    ON order_items (product_id);

-- Немного спорный индекс — может оказаться малоиспользуемым
CREATE INDEX idx_order_items_quantity_price
    ON order_items (quantity, price);

-- ============================================
-- ДАННЫЕ
-- ============================================

-- 1) Customers (~50 000)
INSERT INTO customers (full_name, email, country, city, created_at)
SELECT
    'User ' || g AS full_name,
    'user' || g || '@example.com' AS email,
    (ARRAY['US','DE','FR','FI','PL','IN','BR','JP'])
      [1 + floor(random() * 8)::int] AS country,
    (ARRAY['Helsinki','Berlin','Paris','Warsaw','New York','Tokyo','Sao Paulo','Oslo'])
      [1 + floor(random() * 8)::int] AS city,
    now() - (random() * 365 || ' days')::interval AS created_at
FROM generate_series(1, 50000) AS g;

-- 2) Products (~5 000)
INSERT INTO products (name, category, price, created_at)
SELECT
    'Product ' || g AS name,
    (ARRAY['electronics','books','clothes','sports','food','toys'])
      [1 + floor(random() * 6)::int] AS category,
    round( (5 + random()*495)::numeric, 2) AS price,
    now() - (random() * 365 || ' days')::interval AS created_at
FROM generate_series(1, 5000) AS g;

-- 3) Orders (~200 000)
-- customer_id всегда валидный: выбираем из существующих id (они 1..N после чистого старта)
WITH c_bounds AS (
    SELECT min(id) AS min_id, max(id) AS max_id FROM customers
)
INSERT INTO orders (customer_id, status, created_at)
SELECT
    (
      SELECT min_id + floor(random() * (max_id - min_id + 1))::bigint
      FROM c_bounds
    ) AS customer_id,
    (ARRAY['new','processing','paid','shipped','cancelled'])
      [1 + floor(random() * 5)::int] AS status,
    now() - (random() * 365 || ' days')::interval AS created_at
FROM generate_series(1, 200000) AS g;

-- 4) Order items (~≈600k–1M)
-- Для каждого заказа генерим 1–5 позиций, все FK валидные.

WITH p_bounds AS (
    SELECT min(id) AS min_id, max(id) AS max_id FROM products
),
orders_with_items AS (
    SELECT
        o.id AS order_id,
        1 + floor(random() * 5)::int AS item_count  -- 1..5 позиций
    FROM orders o
)
INSERT INTO order_items (order_id, product_id, quantity, price)
SELECT
    ow.order_id,
    (
      SELECT min_id + floor(random() * (max_id - min_id + 1))::bigint
      FROM p_bounds
    ) AS product_id,
    1 + floor(random() * 5)::int AS quantity,       -- 1..5
    round( (5 + random()*495)::numeric, 2) AS price
FROM orders_with_items ow,
     LATERAL generate_series(1, ow.item_count) AS g(n);

-- ============================================
-- ANALYZE
-- ============================================

ANALYZE customers;
ANALYZE products;
ANALYZE orders;
ANALYZE order_items;