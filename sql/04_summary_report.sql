-- =====================================================================
-- 04_summary_report.sql  -  Summary report for management
--
-- Report A: one table with all KPIs, Jan-Aug 2017 vs Jan-Aug 2018
--           (the same 8 months each year, so the comparison is fair).
-- Report B: quarterly scorecard.
-- =====================================================================

-- Report A. KPI summary: 2017 vs 2018 (January - August)
WITH orders_p AS (
    SELECT o.*,
           CASE WHEN order_purchase_timestamp >= '2017-01-01' AND order_purchase_timestamp < '2017-09-01' THEN '2017'
                WHEN order_purchase_timestamp >= '2018-01-01' AND order_purchase_timestamp < '2018-09-01' THEN '2018'
           END AS period
    FROM orders o
),
order_revenue AS (
    SELECT order_id, SUM(price) AS revenue
    FROM order_items
    GROUP BY order_id
),
review_per_order AS (
    SELECT order_id, AVG(review_score) AS score
    FROM reviews
    GROUP BY order_id
),
first_order AS (                          -- when each customer bought for the first time
    SELECT customer_id, MIN(order_purchase_timestamp) AS first_purchase
    FROM orders
    WHERE order_status = 'delivered'
    GROUP BY customer_id
),
stats AS (
    SELECT p.period,
           COUNT(*)                                                                 AS all_orders,
           SUM(CASE WHEN p.order_status = 'delivered' THEN 1 ELSE 0 END)           AS delivered_orders,
           SUM(CASE WHEN p.order_status = 'delivered' THEN r.revenue END)          AS revenue,
           COUNT(DISTINCT CASE WHEN p.order_status = 'delivered' THEN p.customer_id END) AS active_customers,
           COUNT(DISTINCT CASE WHEN p.order_status = 'delivered'
                                AND p.order_purchase_timestamp = f.first_purchase
                               THEN p.customer_id END)                              AS new_customers,
           AVG(CASE WHEN p.order_status = 'delivered' AND p.order_delivered_customer_date IS NOT NULL
                    THEN CASE WHEN p.order_delivered_customer_date <= p.order_estimated_delivery_date
                              THEN 1.0 ELSE 0.0 END END)                            AS on_time_rate,
           AVG(CASE WHEN p.order_status = 'delivered'
                    THEN julianday(p.order_delivered_customer_date)
                       - julianday(p.order_purchase_timestamp) END)                AS delivery_days,
           AVG(CASE WHEN p.order_status = 'delivered' THEN rv.score END)           AS review_score,
           AVG(CASE WHEN p.order_status IN ('canceled', 'unavailable') THEN 1.0 ELSE 0.0 END) AS lost_rate
    FROM orders_p p
    LEFT JOIN order_revenue r     ON r.order_id = p.order_id
    LEFT JOIN review_per_order rv ON rv.order_id = p.order_id
    LEFT JOIN first_order f       ON f.customer_id = p.customer_id
    WHERE p.period IS NOT NULL
    GROUP BY p.period
),
metrics AS (
    SELECT 1 AS n, 'Delivered orders' AS metric, period, delivered_orders * 1.0 AS value FROM stats
    UNION ALL SELECT 2, 'Revenue, BRL',                period, revenue                         FROM stats
    UNION ALL SELECT 3, 'Average order value, BRL',    period, revenue / delivered_orders      FROM stats
    UNION ALL SELECT 4, 'Active customers',            period, active_customers                FROM stats
    UNION ALL SELECT 5, 'New customers',               period, new_customers                   FROM stats
    UNION ALL SELECT 6, 'On-time delivery, %',         period, 100 * on_time_rate              FROM stats
    UNION ALL SELECT 7, 'Average delivery time, days', period, delivery_days                   FROM stats
    UNION ALL SELECT 8, 'Average review score (1-5)',  period, review_score                    FROM stats
    UNION ALL SELECT 9, 'Lost orders (canceled/unavailable), %', period, 100 * lost_rate      FROM stats
)
SELECT metric,
       ROUND(MAX(CASE WHEN period = '2017' THEN value END), 2) AS jan_aug_2017,
       ROUND(MAX(CASE WHEN period = '2018' THEN value END), 2) AS jan_aug_2018,
       ROUND(100.0 * (MAX(CASE WHEN period = '2018' THEN value END)
                    - MAX(CASE WHEN period = '2017' THEN value END))
                    / MAX(CASE WHEN period = '2017' THEN value END), 1) AS change_pct
FROM metrics
GROUP BY n, metric
ORDER BY n;


-- Report B. Quarterly scorecard (full quarters only: 2017-Q1 ... 2018-Q2)
WITH base AS (
    SELECT o.order_id,
           strftime('%Y', o.order_purchase_timestamp) || '-Q' ||
           ((CAST(strftime('%m', o.order_purchase_timestamp) AS INTEGER) + 2) / 3) AS quarter,
           o.order_delivered_customer_date <= o.order_estimated_delivery_date     AS on_time
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '2017-01-01'
      AND o.order_purchase_timestamp <  '2018-07-01'
),
q AS (
    SELECT b.quarter,
           COUNT(DISTINCT b.order_id)                       AS orders,
           SUM(i.price)                                     AS revenue
    FROM base b
    JOIN order_items i ON i.order_id = b.order_id
    GROUP BY b.quarter
),
q_quality AS (
    SELECT b.quarter,
           AVG(b.on_time) AS on_time_rate,
           AVG(r.score)   AS review_score
    FROM base b
    LEFT JOIN (SELECT order_id, AVG(review_score) AS score FROM reviews GROUP BY order_id) r
           ON r.order_id = b.order_id
    GROUP BY b.quarter
)
SELECT q.quarter,
       q.orders,
       ROUND(q.revenue, 0)                                                    AS revenue,
       ROUND(100.0 * (q.revenue - LAG(q.revenue) OVER (ORDER BY q.quarter))
                   / LAG(q.revenue) OVER (ORDER BY q.quarter), 1)            AS revenue_growth_pct,
       ROUND(q.revenue / q.orders, 1)                                         AS avg_order_value,
       ROUND(100.0 * qq.on_time_rate, 1)                                      AS on_time_pct,
       ROUND(qq.review_score, 2)                                              AS avg_review_score
FROM q
JOIN q_quality qq ON qq.quarter = q.quarter
ORDER BY q.quarter;
