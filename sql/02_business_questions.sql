-- =====================================================================
-- 02_business_questions.sql  -  8 manager questions and the SQL answers
--
-- Rules used in all questions:
--   * Revenue = SUM(order_items.price) of DELIVERED orders, in BRL.
--     (Delivery cost "freight_value" is not counted as revenue.)
--   * Canceled / unavailable / not yet delivered orders are not sales.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Q1. "Are our sales growing? Show me revenue and orders by month,
--      and the growth compared with the previous month."
-- Techniques: CTE, GROUP BY, window function LAG
-- Only full months (Jan 2017 - Aug 2018); earlier/later months are incomplete.
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT strftime('%Y-%m', o.order_purchase_timestamp) AS month,
           COUNT(DISTINCT o.order_id)                     AS orders,
           ROUND(SUM(i.price), 0)                         AS revenue
    FROM orders o
    JOIN order_items i ON i.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '2017-01-01'
      AND o.order_purchase_timestamp <  '2018-09-01'
    GROUP BY month
)
SELECT month,
       orders,
       revenue,
       ROUND(revenue / orders, 1)                                       AS avg_order_value,
       ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
                   / LAG(revenue) OVER (ORDER BY month), 1)            AS revenue_growth_pct
FROM monthly
ORDER BY month;


-- ---------------------------------------------------------------------
-- Q2. "Which product categories make us the most money,
--      and what share of total revenue does each one have?"
-- Techniques: JOIN of 4 tables, COALESCE for missing names,
--             window SUM() OVER () for the share, RANK()
-- ---------------------------------------------------------------------
WITH cat AS (
    SELECT COALESCE(t.product_category_name_english,
                    p.product_category_name, 'unknown')  AS category,
           COUNT(DISTINCT o.order_id)                    AS orders,
           ROUND(SUM(i.price), 0)                        AS revenue
    FROM orders o
    JOIN order_items i               ON i.order_id = o.order_id
    JOIN products p                  ON p.product_id = i.product_id
    LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY category
)
SELECT RANK() OVER (ORDER BY revenue DESC)                          AS rank,
       category,
       orders,
       revenue,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 1)             AS share_pct,
       ROUND(100.0 * SUM(revenue) OVER (ORDER BY revenue DESC)
                   / SUM(revenue) OVER (), 1)                       AS cumulative_share_pct
FROM cat
ORDER BY revenue DESC
LIMIT 15;


-- ---------------------------------------------------------------------
-- Q3. "Which states are our biggest markets, and how fast do we deliver there?"
-- Techniques: JOIN, GROUP BY, HAVING, date difference with julianday()
-- ---------------------------------------------------------------------
WITH order_value AS (
    SELECT order_id, SUM(price) AS order_revenue
    FROM order_items
    GROUP BY order_id
)
SELECT c.customer_state                                             AS state,
       COUNT(*)                                                     AS orders,
       ROUND(SUM(v.order_revenue), 0)                               AS revenue,
       ROUND(AVG(v.order_revenue), 1)                               AS avg_order_value,
       ROUND(AVG(julianday(o.order_delivered_customer_date)
               - julianday(o.order_purchase_timestamp)), 1)         AS avg_delivery_days,
       ROUND(100.0 * AVG(CASE WHEN o.order_delivered_customer_date
                                 > o.order_estimated_delivery_date
                              THEN 1 ELSE 0 END), 1)                AS late_pct
FROM orders o
JOIN customers c   ON c.customer_id = o.customer_id
JOIN order_value v ON v.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
HAVING COUNT(*) >= 500          -- ignore very small states
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- Q4. "Do late deliveries hurt customer satisfaction? How much?"
-- Techniques: two CTEs, CASE, LEFT JOIN, aggregation
-- A review duplicate problem (see DQ5/DQ6) is solved by taking
-- one average score per order before joining.
-- ---------------------------------------------------------------------
WITH delivery AS (
    SELECT order_id,
           CASE WHEN order_delivered_customer_date > order_estimated_delivery_date
                THEN 'late' ELSE 'on time' END                       AS delivery_status,
           julianday(order_delivered_customer_date)
         - julianday(order_purchase_timestamp)                        AS delivery_days
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
),
review_per_order AS (
    SELECT order_id, AVG(review_score) AS score
    FROM reviews
    GROUP BY order_id
)
SELECT d.delivery_status,
       COUNT(*)                                                     AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)          AS share_of_orders_pct,
       ROUND(AVG(d.delivery_days), 1)                               AS avg_delivery_days,
       ROUND(AVG(r.score), 2)                                       AS avg_review_score,
       ROUND(100.0 * SUM(CASE WHEN r.score <= 2 THEN 1 ELSE 0 END)
                   / COUNT(r.score), 1)                             AS negative_reviews_pct
FROM delivery d
LEFT JOIN review_per_order r ON r.order_id = d.order_id
GROUP BY d.delivery_status;


-- ---------------------------------------------------------------------
-- Q5. "Do our customers come back? How many buy a second time,
--      and how long do they wait before the second order?"
-- Techniques: CTE, window ROW_NUMBER() and LAG() per customer
-- ---------------------------------------------------------------------
WITH customer_orders AS (
    SELECT customer_id,
           order_purchase_timestamp,
           ROW_NUMBER() OVER (PARTITION BY customer_id
                              ORDER BY order_purchase_timestamp)         AS order_number,
           LAG(order_purchase_timestamp) OVER (PARTITION BY customer_id
                              ORDER BY order_purchase_timestamp)         AS previous_order
    FROM orders
    WHERE order_status = 'delivered'
)
SELECT COUNT(DISTINCT customer_id)                                       AS customers,
       COUNT(DISTINCT CASE WHEN order_number = 2 THEN customer_id END)   AS repeat_customers,
       ROUND(100.0 * COUNT(DISTINCT CASE WHEN order_number = 2 THEN customer_id END)
                   / COUNT(DISTINCT customer_id), 2)                     AS repeat_rate_pct,
       ROUND(AVG(CASE WHEN order_number = 2
                      THEN julianday(order_purchase_timestamp) - julianday(previous_order)
                 END), 0)                                                AS avg_days_to_2nd_order
FROM customer_orders;


-- ---------------------------------------------------------------------
-- Q6. "How much do we depend on our biggest sellers?
--      What share of revenue comes from the top 10% of sellers?"
-- Techniques: CTE, window NTILE(10) to split sellers into 10 groups
-- ---------------------------------------------------------------------
WITH seller_revenue AS (
    SELECT i.seller_id,
           SUM(i.price) AS revenue
    FROM order_items i
    JOIN orders o ON o.order_id = i.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY i.seller_id
),
ranked AS (
    SELECT seller_id, revenue,
           NTILE(10) OVER (ORDER BY revenue DESC) AS decile   -- 1 = top 10%
    FROM seller_revenue
)
SELECT decile,
       COUNT(*)                                                    AS sellers,
       ROUND(SUM(revenue), 0)                                      AS revenue,
       ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS share_of_revenue_pct
FROM ranked
GROUP BY decile
ORDER BY decile;


-- ---------------------------------------------------------------------
-- Q7. "How do customers pay? Do people who pay in installments spend more?"
-- Techniques: CTE, CASE groups, GROUP BY, window share
-- ---------------------------------------------------------------------
WITH main_payment AS (               -- the first (main) payment of each delivered order
    SELECT p.order_id, p.payment_type, p.payment_installments
    FROM payments p
    JOIN orders o ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
      AND p.payment_sequential = 1
),
order_total AS (
    SELECT order_id, SUM(payment_value) AS paid
    FROM payments
    GROUP BY order_id
)
SELECT m.payment_type,
       CASE WHEN m.payment_installments <= 1 THEN '1 payment'
            WHEN m.payment_installments <= 5 THEN '2-5 installments'
            ELSE '6+ installments' END                              AS installments,
       COUNT(*)                                                     AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)          AS share_pct,
       ROUND(AVG(t.paid), 1)                                        AS avg_paid_per_order
FROM main_payment m
JOIN order_total t ON t.order_id = m.order_id
GROUP BY m.payment_type, installments
HAVING COUNT(*) >= 100
ORDER BY orders DESC;


-- ---------------------------------------------------------------------
-- Q8. "Which big categories have the unhappiest customers,
--      and is it because of late delivery?"
-- Techniques: 3 CTEs, JOINs, HAVING, ORDER BY a calculated column
-- ---------------------------------------------------------------------
WITH review_per_order AS (
    SELECT order_id, AVG(review_score) AS score
    FROM reviews
    GROUP BY order_id
),
order_category AS (                  -- category of the first item in each order
    SELECT i.order_id,
           COALESCE(t.product_category_name_english,
                    p.product_category_name, 'unknown') AS category
    FROM order_items i
    JOIN products p                  ON p.product_id = i.product_id
    LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name
    WHERE i.order_item_id = 1
),
base AS (
    SELECT oc.category, r.score,
           CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                THEN 1 ELSE 0 END AS is_late
    FROM orders o
    JOIN order_category oc   ON oc.order_id = o.order_id
    JOIN review_per_order r  ON r.order_id  = o.order_id
    WHERE o.order_status = 'delivered'
)
SELECT category,
       COUNT(*)                                                     AS reviewed_orders,
       ROUND(AVG(score), 2)                                         AS avg_review_score,
       ROUND(100.0 * AVG(CASE WHEN score <= 2 THEN 1 ELSE 0 END), 1) AS negative_pct,
       ROUND(100.0 * AVG(is_late), 1)                               AS late_pct
FROM base
GROUP BY category
HAVING COUNT(*) >= 1000          -- only big categories
ORDER BY avg_review_score ASC
LIMIT 10;
