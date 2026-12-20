-- =====================================================================
-- 00_schema.sql  -  Database structure (SQLite)
-- Business: Olist, an online marketplace in Brazil. Small shops (sellers)
-- sell products to customers through one website. Data: Sep 2016 - Oct 2018.
--
-- How the tables connect:
--   customers 1 --- * orders 1 --- * order_items * --- 1 products * --- 1 category_translation
--                         |                 \
--                         |                  * --- 1 sellers
--                         |--- * payments
--                         |--- * reviews
-- =====================================================================

-- One row per real customer (person)
CREATE TABLE customers (
    customer_id     INTEGER PRIMARY KEY,
    customer_city   TEXT,
    customer_state  TEXT              -- 2-letter Brazilian state code, e.g. SP = Sao Paulo
);

-- One row per order
CREATE TABLE orders (
    order_id                       INTEGER PRIMARY KEY,
    customer_id                    INTEGER REFERENCES customers(customer_id),
    order_status                   TEXT,   -- delivered, shipped, canceled, unavailable, invoiced, processing, created, approved
    order_purchase_timestamp       TEXT,   -- when the customer placed the order
    order_approved_at              TEXT,   -- when payment was approved
    order_delivered_carrier_date   TEXT,   -- when the seller handed it to the delivery company
    order_delivered_customer_date  TEXT,   -- when the customer received it
    order_estimated_delivery_date  TEXT    -- delivery date promised to the customer
);

-- One row per product line inside an order
CREATE TABLE order_items (
    order_id       INTEGER REFERENCES orders(order_id),
    order_item_id  INTEGER,                -- line number inside the order: 1, 2, 3 ...
    product_id     INTEGER REFERENCES products(product_id),
    seller_id      INTEGER REFERENCES sellers(seller_id),
    price          REAL,                   -- product price, BRL (Brazilian real)
    freight_value  REAL,                   -- delivery cost for this line, BRL
    PRIMARY KEY (order_id, order_item_id)
);

-- One row per payment (an order can be paid in parts, e.g. voucher + card)
CREATE TABLE payments (
    order_id              INTEGER REFERENCES orders(order_id),
    payment_sequential    INTEGER,
    payment_type          TEXT,            -- credit_card, boleto (bank slip), voucher, debit_card
    payment_installments  INTEGER,         -- number of monthly installments
    payment_value         REAL,            -- BRL
    PRIMARY KEY (order_id, payment_sequential)
);

-- Customer reviews after delivery (score 1 = very bad ... 5 = excellent)
-- No primary key on purpose: the original data has duplicates (see 01_data_quality.sql)
CREATE TABLE reviews (
    review_id                INTEGER,
    order_id                 INTEGER REFERENCES orders(order_id),
    review_score             INTEGER,
    has_comment              INTEGER,      -- 1 if the customer wrote a text comment
    review_creation_date     TEXT,
    review_answer_timestamp  TEXT
);

CREATE TABLE products (
    product_id             INTEGER PRIMARY KEY,
    product_category_name  TEXT REFERENCES category_translation(product_category_name),  -- Portuguese name
    product_photos_qty     INTEGER,
    product_weight_g       INTEGER
);

CREATE TABLE sellers (
    seller_id     INTEGER PRIMARY KEY,
    seller_city   TEXT,
    seller_state  TEXT
);

-- Portuguese category name -> English category name
CREATE TABLE category_translation (
    product_category_name          TEXT PRIMARY KEY,
    product_category_name_english  TEXT
);

CREATE INDEX idx_orders_customer ON orders(customer_id);
CREATE INDEX idx_items_product   ON order_items(product_id);
CREATE INDEX idx_items_seller    ON order_items(seller_id);
CREATE INDEX idx_reviews_order   ON reviews(order_id);
