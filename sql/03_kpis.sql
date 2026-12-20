-- =====================================================================
-- 03_kpis.sql  -  Five key performance indicators (KPIs)
-- Each KPI: what it means for the business + one query.
-- =====================================================================

-- KPI 1. Revenue and Average Order Value (AOV)
-- Revenue shows the size of the business; AOV = revenue / number of orders
-- shows how much a customer spends in one order. Higher AOV = more money
-- from the same number of customers.
SELECT COUNT(DISTINCT o.order_id)                          AS delivered_orders,
       ROUND(SUM(i.price), 0)                              AS revenue_brl,
       ROUND(SUM(i.price) / COUNT(DISTINCT o.order_id), 2) AS avg_order_value_brl
FROM orders o
JOIN order_items i ON i.order_id = o.order_id
WHERE o.order_status = 'delivered';


-- KPI 2. On-time delivery rate
-- Share of delivered orders that arrived on or before the date we promised.
-- It is the main driver of customer satisfaction (see Q4).
SELECT ROUND(100.0 * SUM(CASE WHEN order_delivered_customer_date <= order_estimated_delivery_date
                              THEN 1 ELSE 0 END) / COUNT(*), 1) AS on_time_delivery_pct
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL;


-- KPI 3. Customer satisfaction: average review score and negative review rate
-- Average score (1-5) and share of 1-2 star reviews. Unhappy customers
-- do not come back and write bad public reviews.
WITH review_per_order AS (
    SELECT order_id, AVG(review_score) AS score
    FROM reviews
    GROUP BY order_id              -- removes duplicate reviews (see DQ6)
)
SELECT ROUND(AVG(score), 2)                                           AS avg_review_score,
       ROUND(100.0 * SUM(CASE WHEN score <= 2 THEN 1 ELSE 0 END) / COUNT(*), 1) AS negative_review_pct
FROM review_per_order;


-- KPI 4. Repeat customer rate
-- Share of customers who made 2 or more delivered orders. It shows loyalty:
-- winning a new customer costs more than keeping an old one.
WITH per_customer AS (
    SELECT customer_id, COUNT(*) AS orders
    FROM orders
    WHERE order_status = 'delivered'
    GROUP BY customer_id
)
SELECT COUNT(*)                                                         AS customers,
       SUM(CASE WHEN orders >= 2 THEN 1 ELSE 0 END)                     AS repeat_customers,
       ROUND(100.0 * SUM(CASE WHEN orders >= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct
FROM per_customer;


-- KPI 5. Lost order rate (canceled + unavailable)
-- Share of all orders that were never completed. Every lost order is
-- lost revenue and a disappointed customer.
SELECT COUNT(*)                                                                   AS all_orders,
       SUM(CASE WHEN order_status IN ('canceled', 'unavailable') THEN 1 ELSE 0 END) AS lost_orders,
       ROUND(100.0 * SUM(CASE WHEN order_status IN ('canceled', 'unavailable') THEN 1 ELSE 0 END)
                   / COUNT(*), 2)                                                AS lost_order_pct
FROM orders;
