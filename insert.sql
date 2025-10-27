
-- 2) 50 customers (EN names, unique emails, countries repeat)
WITH names AS (
  SELECT unnest(ARRAY[
    'Liam Johnson','Emma Williams','Noah Brown','Olivia Jones','William Miller',
    'Ava Davis','James Garcia','Sophia Rodriguez','Benjamin Martinez','Isabella Hernandez',
    'Lucas Lopez','Mia Gonzalez','Henry Wilson','Charlotte Anderson','Alexander Thomas',
    'Amelia Taylor','Michael Moore','Evelyn Jackson','Daniel Martin','Harper Lee',
    'Jacob Perez','Abigail Thompson','Logan White','Emily Harris','Jackson Sanchez',
    'Elizabeth Clark','Aiden Ramirez','Sofia Lewis','Samuel Walker','Avery Young',
    'David Allen','Ella King','Joseph Wright','Grace Scott','Carter Torres',
    'Chloe Nguyen','Owen Hill','Nora Green','Wyatt Adams','Lily Baker',
    'Matthew Nelson','Hannah Hall','Jack Rivera','Zoey Campbell','Luke Mitchell',
    'Aria Carter','Jayden Roberts','Layla Turner','Gabriel Phillips','Scarlett Parker'
  ]) AS full_name
), numbered AS (
  SELECT row_number() OVER () AS rn, full_name FROM names
)
INSERT INTO customers (name, email, country, created_at)
SELECT
  n.full_name,
  lower(regexp_replace(n.full_name, '\s+', '.', 'g')) || '@example.com' AS email,
  (ARRAY['Germany','Poland','Netherlands','France','Italy','Spain','United Kingdom','United States','Canada','Australia'])
    [((n.rn - 1) % 10) + 1] AS country,
  now()
    - ((n.rn % 30) * INTERVAL '1 day')
    - ((floor(random()*86400))::int * INTERVAL '1 second')               -- разносим по времени суток
FROM numbered n;

-- 3) 50 products in 9 categories
WITH items AS (
  SELECT row_number() OVER () AS rn,
         unnest(ARRAY[
           'Espresso Beans House Blend',
           'Espresso Beans Dark Roast',
           'Cold Brew Bottle 500ml',
           'Drip Coffee Morning Light',
           'French Press 600ml',
           'AeroPress Go',
           'Pour-Over Cone V60',
           'Reusable Coffee Cup 350ml',
           'Latte Art Pitcher 350ml',
           'Coffee Grinder Hand Mill',
           'Matcha Powder Premium',
           'Jasmine Green Tea',
           'Earl Grey Black Tea',
           'Chamomile Herbal Tea',
           'Chai Masala Concentrate',
           'Oolong Tea Classic',
           'Assam Breakfast Tea',
           'Sencha Green Tea',
           'Croissant Butter',
           'Almond Croissant',
           'Blueberry Muffin',
           'Chocolate Chip Cookie',
           'Cinnamon Roll',
           'Banana Bread Slice',
           'Cheesecake Slice',
           'Ham & Cheese Baguette',
           'Turkey Club Sandwich',
           'Veggie Hummus Sandwich',
           'Chicken Caesar Wrap',
           'Tuna Melt Panini',
           'Greek Salad Box',
           'Quinoa Veggie Bowl',
           'Caesar Salad Box',
           'Fruit Salad Cup',
           'Orange Juice Fresh',
           'Apple Juice Cold-Pressed',
           'Carrot Ginger Juice',
           'Green Smoothie Spinach',
           'Berry Blast Smoothie',
           'Mango Lassi Smoothie',
           'Tote Bag Coffee Lover',
           'Enamel Pin Espresso',
           'Sticker Pack Barista',
           'Ceramic Mug 350ml',
           'Thermal Tumbler 500ml',
           'Digital Scale Barista',
           'Milk Frother Wand',
           'Tamper 58mm',
           'Knock Box Mini',
           'Paper Filters #2'
         ]) AS name
)
INSERT INTO products (name, category)
SELECT
  i.name,
  (ARRAY['Coffee','Tea','Pastry','Sandwiches','Salad','Juice','Smoothie','Merch','Equipment'])
    [((i.rn - 1) % 9) + 1] AS category
FROM items i;

-- 4) 60 orders (status limited by CHECK; total_amount updated later)
WITH s AS (SELECT generate_series(1,60) AS n)
INSERT INTO orders (customer_id, order_date, status, total_amount)
SELECT
  ((n - 1) % 50) + 1 AS customer_id,
  now()
    - ((n % 45) * INTERVAL '1 day')
    - ((floor(random()*86400))::int * INTERVAL '1 second'),
  (ARRAY['pending','paid','delivered','cancelled'])[((n - 1) % 4) + 1],
  0::numeric(12,2)
FROM s;

-- 5) order_items: 1–4 per order; random products; qty 1–5; price 5–35
WITH counts AS (
  SELECT o.order_id, 1 + ((row_number() OVER (ORDER BY o.order_id)) % 4) AS items_cnt
  FROM orders o
),
expanded AS (
  SELECT c.order_id, generate_series(1, c.items_cnt) AS item_no
  FROM counts c
)
INSERT INTO order_items (order_id, product_id, qty, unit_price)
SELECT
  e.order_id,
  ((e.order_id + e.item_no) % 50) + 1                          AS product_id,
  1 + ((e.order_id + e.item_no) % 5)                           AS qty,
  ROUND( (5 + (random()*30))::numeric, 2)                      AS unit_price
FROM expanded e;

-- 6) Recalculate totals from items
UPDATE orders o
SET total_amount = r.sum_total
FROM (
  SELECT oi.order_id, SUM(oi.qty * oi.unit_price)::numeric(12,2) AS sum_total
  FROM order_items oi
  GROUP BY oi.order_id
) r
WHERE o.order_id = r.order_id;

-- 7) payments: ~70% orders paid, methods cycled
WITH paid_orders AS (
  SELECT o.order_id, o.order_date, o.total_amount,
         (random() < 0.7) AS will_pay
  FROM orders o
)
INSERT INTO payments (order_id, paid_at, method, amount)
SELECT
  p.order_id,
  p.order_date + ((p.order_id % 5) * INTERVAL '1 day') + ((floor(random()*3600))::int * INTERVAL '1 second'),
  (ARRAY['card','cash','bank','paypal'])[((p.order_id - 1) % 4) + 1],
  p.total_amount
FROM paid_orders p
WHERE p.will_pay;

COMMIT;

-- Проверки (по желанию):
-- SELECT COUNT(*) FROM customers;   -- 50
-- SELECT COUNT(*) FROM products;    -- 50
-- SELECT category, COUNT(*) FROM products GROUP BY 1 ORDER BY 1;
-- SELECT COUNT(*) FROM orders;      -- 60
-- SELECT COUNT(*) FROM order_items; -- > 60 (1..4/заказ)
-- SELECT COUNT(*) FROM payments;    -- ~42

BEGIN;

-- 0) На всякий случай очистим позиции
DELETE FROM order_items;

-- 1) Для каждого заказа создадим 1–4 позиций
--    product_id выбираем по кругу из существующих products,
--    qty = 1..5, unit_price = 5..35
INSERT INTO order_items (order_id, product_id, qty, unit_price)
SELECT
  o.order_id,
  ((o.order_id + g.n) % (SELECT COUNT(*) FROM products)) + 1 AS product_id,
  1 + ((o.order_id + g.n) % 5)                              AS qty,
  ROUND((5 + random()*30)::numeric, 2)                      AS unit_price
FROM orders o
CROSS JOIN LATERAL generate_series(1, 1 + (o.order_id % 4)) AS g(n);

-- 2) Пересчитаем суммы заказов из позиций
UPDATE orders SET total_amount = 0;

UPDATE orders o
SET total_amount = r.sum_total
FROM (
  SELECT order_id, SUM(qty * unit_price)::numeric(12,2) AS sum_total
  FROM order_items
  GROUP BY order_id
) r
WHERE o.order_id = r.order_id;

COMMIT;


INSERT INTO customers (name, email, country, created_at)
VALUES
  ('Peter Watson',   'peter.watson+noorders@example.com',   'United Kingdom', now()),
  ('Linda Stewart',  'linda.stewart+noorders@example.com',  'Canada',         now());