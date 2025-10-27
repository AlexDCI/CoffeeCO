-- Returns up to 50 customer–order rows, including customers with no orders.
-- RIGHT JOIN keeps all customers; for those without orders, order columns are NULL.
-- Rows are sorted by most recent order_id first; NULL order_ids (no orders) go last.
SELECT
  o.order_id,
  o.order_date,
  c.customer_id,
  c.name AS customer
FROM orders AS o
RIGHT JOIN customers AS c
  ON o.customer_id = c.customer_id
ORDER BY o.order_id DESC NULLS LAST
LIMIT 50;



-- Show all customers and all orders, including unmatched rows on either side.
-- FULL JOIN returns:
--   • customers without orders (order columns will be NULL)
--   • orders without a matching customer (customer columns will be NULL)
--   • matching customer–order pairs

SELECT
  c.customer_id,               -- customer identifier (NULL if no matching customer)
  c.name AS customer,          -- customer name
  o.order_id,                  -- order identifier (NULL if no matching order)
  o.order_date                 -- order date
FROM customers AS c
FULL JOIN orders AS o
  ON o.customer_id = c.customer_id

-- Sort primarily by customer_id placing NULLs first,
-- then within each customer sort by order_id, also with NULLs first.
ORDER BY
  c.customer_id NULLS FIRST,
  o.order_id   NULLS FIRST;


-- List customers who have NO orders.
-- LEFT JOIN keeps all customers; matching orders (if any) come from o.
-- The WHERE filter o.order_id IS NULL removes rows where a match existed,
-- leaving only customers with no corresponding order.
-- Finally, sort by customer_id.

SELECT
  c.customer_id,
  c.name
FROM customers AS c
LEFT JOIN orders AS o
  ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL
ORDER BY c.customer_id;


-- Order summary with a compact item list and totals (last 30 rows by date / id)
-- For each order, show: date, customer, country, a comma-separated list of items (name*qty),
-- the computed sum of line totals, and the stored order total.

SELECT 
  o.order_id,                                   -- order identifier
  o.order_date::date AS day,                    -- order date truncated to day
  c.country,                                    -- customer's country
  c.name AS customer,                           -- customer name

  -- Concatenate items of the order as "ProductName*Qty", sorted by product name,
  -- separated by comma and space. Example: "Latte*2, Cookie*1"
  STRING_AGG(FORMAT('%s*%s', p.name, oi.qty), ', ' ORDER BY p.name) AS items,

  -- Sum of line totals across order items (qty * unit_price), rounded to 2 decimals
  SUM(oi.qty * oi.unit_price)::numeric(12,2) AS items_total,

  o.total_amount                                -- order total stored in the orders table
FROM orders o
JOIN customers   c  ON c.customer_id = o.customer_id     -- bring customer info
JOIN order_items oi ON oi.order_id    = o.order_id        -- bring order lines
JOIN products    p  ON p.product_id   = oi.product_id     -- bring product names

-- Aggregate to one row per order (plus displayed attributes)
GROUP BY o.order_id, day, c.country, c.name, o.total_amount

-- Most recent days first, then newest orders within the day
ORDER BY day DESC, o.order_id DESC

-- Return only the first 30 rows
LIMIT 30;


-- Payments for recently paid orders (last 30 days)
-- Show order id, customer name, payment method and amount, and the order date.
-- Join orders → customers → payments; filter to orders with status = 'paid'
-- and placed within the last 30 days. Sort newest orders first.

SELECT 
  o.order_id,                -- order identifier
  c.name AS customer,        -- customer name
  pmt.method,                -- payment method (card/cash/bank/paypal)
  pmt.amount,                -- payment amount
  o.order_date               -- when the order was placed
FROM orders AS o
JOIN customers AS c
  ON c.customer_id = o.customer_id
JOIN payments AS pmt
  ON pmt.order_id = o.order_id
WHERE o.status = 'paid'                                -- only fully paid orders
  AND o.order_date >= now() - interval '30 days'       -- only recent 30 days
ORDER BY o.order_date DESC;                            -- newest first


-- Country-level LTV leaderboard: top customers by total paid amount, ranked within each country.
-- Steps:
-- 1) Join customers → orders; keep only paid orders.
-- 2) Aggregate per customer to compute LTV = SUM(total_amount).
-- 3) Use a window RANK() partitioned by country to rank customers by LTV (higher is better).
-- 4) Sort by country and rank; show up to 50 rows.

SELECT 
  c.country,                               -- customer's country (partition key)
  c.customer_id,                           -- customer identifier
  c.name,                                  -- customer name

  SUM(o.total_amount) AS ltv,              -- lifetime value: sum of paid order totals per customer

  -- rank each customer within their country by LTV (ties get the same rank; next rank is skipped)
  RANK() OVER (
    PARTITION BY c.country
    ORDER BY SUM(o.total_amount) DESC
  ) AS rnk_in_country

FROM customers AS c
JOIN orders AS o
  ON o.customer_id = c.customer_id
WHERE o.status = 'paid'                    -- consider only paid orders for LTV
GROUP BY c.country, c.customer_id, c.name  -- aggregate to one row per customer
ORDER BY c.country, rnk_in_country         -- list countries, best customers first within each
LIMIT 50;                                  -- return first 50 rows


-- Daily GMV and 7-day rolling sum (paid orders only)

WITH daily AS (
  -- Aggregate GMV per calendar day from paid orders
  SELECT 
    o.order_date::date AS day,       -- truncate timestamp to date
    SUM(o.total_amount) AS gmv       -- daily gross merchandise value
  FROM orders o 
  WHERE o.status = 'paid'
  GROUP BY o.order_date::date
)

SELECT 
  day,                                -- day (YYYY-MM-DD)
  gmv,                                -- GMV on that day

  -- 7-day rolling GMV: sum of gmv for the current day and the 6 previous days
  SUM(gmv) OVER (
    ORDER BY day
    ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
  ) AS gmv_7_roll

FROM daily
ORDER BY day;                          -- chronological output


