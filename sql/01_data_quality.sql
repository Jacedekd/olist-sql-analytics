-- =====================================================================
-- 01_data_quality.sql  -  Data checks before the analysis
-- Run each query on its own. Results and decisions are in README.md.
-- =====================================================================

-- DQ1. Row count of every table (is the data complete?)
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL SELECT 'orders',               COUNT(*) FROM orders
UNION ALL SELECT 'order_items',          COUNT(*) FROM order_items
UNION ALL SELECT 'payments',             COUNT(*) FROM payments
UNION ALL SELECT 'reviews',              COUNT(*) FROM reviews
UNION ALL SELECT 'products',             COUNT(*) FROM products
UNION ALL SELECT 'sellers',              COUNT(*) FROM sellers
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation;


-- DQ2. Missing values (NULL) in the orders table, by column
SELECT
    COUNT(*)                                                   AS total_orders,
    SUM(CASE WHEN customer_id                   IS NULL THEN 1 ELSE 0 END) AS null_customer,
    SUM(CASE WHEN order_purchase_timestamp      IS NULL THEN 1 ELSE 0 END) AS null_purchase_date,
    SUM(CASE WHEN order_approved_at             IS NULL THEN 1 ELSE 0 END) AS null_approved,
    SUM(CASE WHEN order_delivered_carrier_date  IS NULL THEN 1 ELSE 0 END) AS null_to_carrier,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS null_delivered,
    SUM(CASE WHEN order_estimated_delivery_date IS NULL THEN 1 ELSE 0 END) AS null_estimated
FROM orders;


-- DQ3. Missing delivery date: is it a problem? Split by order status.
-- (A canceled or shipped order has no delivery date - that is normal.)
SELECT order_status,
       COUNT(*) AS orders_without_delivery_date
FROM orders
WHERE order_delivered_customer_date IS NULL
GROUP BY order_status
ORDER BY orders_without_delivery_date DESC;


-- DQ4. Products with missing category, and categories with no English name
SELECT
    SUM(CASE WHEN p.product_category_name IS NULL THEN 1 ELSE 0 END)                     AS products_no_category,
    SUM(CASE WHEN p.product_category_name IS NOT NULL
              AND t.product_category_name IS NULL THEN 1 ELSE 0 END)                     AS products_no_translation,
    SUM(CASE WHEN p.product_weight_g IS NULL THEN 1 ELSE 0 END)                          AS products_no_weight
FROM products p
LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name;


-- DQ5. Duplicates: the same review_id appears more than once
SELECT COUNT(*)            AS duplicated_review_ids,
       SUM(times) - COUNT(*) AS extra_rows
FROM (
    SELECT review_id, COUNT(*) AS times
    FROM reviews
    GROUP BY review_id
    HAVING COUNT(*) > 1
);


-- DQ6. Duplicates: orders that have more than one review
SELECT COUNT(*) AS orders_with_several_reviews
FROM (
    SELECT order_id
    FROM reviews
    GROUP BY order_id
    HAVING COUNT(*) > 1
);


-- DQ7. Duplicates in key tables (should be 0 because of PRIMARY KEY)
SELECT 'orders' AS table_name, COUNT(*) - COUNT(DISTINCT order_id) AS duplicate_rows FROM orders
UNION ALL
SELECT 'customers', COUNT(*) - COUNT(DISTINCT customer_id) FROM customers
UNION ALL
SELECT 'order_items', COUNT(*) - (SELECT COUNT(*) FROM (SELECT DISTINCT order_id, order_item_id FROM order_items)) FROM order_items;


-- DQ8. Orders with no items or no payment (broken links between tables)
SELECT
    (SELECT COUNT(*) FROM orders o
      WHERE NOT EXISTS (SELECT 1 FROM order_items i WHERE i.order_id = o.order_id)) AS orders_without_items,
    (SELECT COUNT(*) FROM orders o
      WHERE NOT EXISTS (SELECT 1 FROM payments p WHERE p.order_id = o.order_id))    AS orders_without_payment;


-- DQ9. Strange values: zero/negative prices, odd payment types, dates out of order
SELECT
    (SELECT COUNT(*) FROM order_items WHERE price <= 0)                          AS zero_or_negative_price,
    (SELECT COUNT(*) FROM payments WHERE payment_type = 'not_defined')           AS undefined_payment_type,
    (SELECT COUNT(*) FROM payments WHERE payment_value = 0)                      AS zero_payments,
    (SELECT COUNT(*) FROM orders
      WHERE order_delivered_customer_date < order_purchase_timestamp)            AS delivered_before_purchase;


-- DQ10. Orders per month: months with very few orders are incomplete
SELECT strftime('%Y-%m', order_purchase_timestamp) AS month,
       COUNT(*) AS orders
FROM orders
GROUP BY month
ORDER BY month;
