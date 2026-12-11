-- Детерминделген тестілік деректер (random() қолданылмайды)

INSERT INTO customers (full_name, email, created_at)
SELECT 'Customer ' || g,
       'customer' || g || '@example.kz',
       timestamp '2026-01-01 09:00' + make_interval(hours => g)
FROM generate_series(1, 50) AS g;

INSERT INTO products (name, price, stock)
SELECT 'Product ' || g,
       (10 + (g * 7) % 90) + 0.99,
       100 + (g * 13) % 50
FROM generate_series(1, 20) AS g;

INSERT INTO orders (customer_id, status, created_at)
SELECT 1 + (g * 7) % 50,
       (ARRAY['new', 'paid', 'shipped', 'cancelled'])[1 + g % 4],
       timestamp '2026-02-01 10:00' + make_interval(hours => g)
FROM generate_series(1, 200) AS g;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT g, p.id, 1 + g % 5, p.price
FROM generate_series(1, 200) AS g
JOIN products p ON p.id = 1 + (g * 3) % 20;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT g, p.id, 1 + (g + 1) % 4, p.price
FROM generate_series(1, 200) AS g
JOIN products p ON p.id = 1 + (g * 5 + 1) % 20;
