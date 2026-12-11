-- Деректер бүтіндігін тексеру: әр кестенің жол саны және мазмұнының MD5 хэші.
-- Көшіруге дейінгі және қалпына келтіруден кейінгі нәтиже бірдей болуы тиіс.
SELECT 'customers',   count(*), md5(coalesce(string_agg(t::text, '|' ORDER BY t.id), '')) FROM customers   t
UNION ALL
SELECT 'products',    count(*), md5(coalesce(string_agg(t::text, '|' ORDER BY t.id), '')) FROM products    t
UNION ALL
SELECT 'orders',      count(*), md5(coalesce(string_agg(t::text, '|' ORDER BY t.id), '')) FROM orders      t
UNION ALL
SELECT 'order_items', count(*), md5(coalesce(string_agg(t::text, '|' ORDER BY t.id), '')) FROM order_items t;
