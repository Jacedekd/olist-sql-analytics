"""
Builds data/ecommerce.db (SQLite) from the original Olist CSV files in raw_csv/.

Source: "Brazilian E-Commerce Public Dataset by Olist" (Kaggle, CC BY-NC-SA 4.0),
real anonymised orders from the Olist marketplace, Sep 2016 - Oct 2018.

Preparation steps (documented so the result can be reproduced):
  1. Long text hash IDs (32 characters) are replaced with short integer IDs.
     The relations between tables stay exactly the same.
  2. In the original data one person gets a new customer_id for every order.
     Here customers holds one row per real person (customer_unique_id),
     so orders.customer_id points to the person. This lets us count repeat buyers.
  3. Product categories are translated to English (category_translation table).
  4. Free-text review comments (in Portuguese) are replaced with a 0/1 flag
     has_comment. Everything else is loaded as it is, including missing values
     and duplicates, so the data-quality checks can find them.

Run:  python3 scripts/build_db.py   (from the project folder)
"""
import csv
import os
import sqlite3
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.path.join(HERE, "..", "raw_csv")
DB = os.path.join(HERE, "..", "data", "ecommerce.db")


def read(name):
    with open(os.path.join(RAW, name), newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def none_if_empty(v):
    return None if v is None or v.strip() == "" else v


def num(v, cast=float):
    v = none_if_empty(v)
    return None if v is None else cast(float(v)) if cast is int else cast(v)


class IdMap:
    def __init__(self):
        self.m = {}

    def __call__(self, key):
        if key not in self.m:
            self.m[key] = len(self.m) + 1
        return self.m[key]


def main():
    if os.path.exists(DB):
        os.remove(DB)
    con = sqlite3.connect(DB)
    with open(os.path.join(HERE, "..", "sql", "00_schema.sql"), encoding="utf-8") as f:
        con.executescript(f.read())

    cust_raw = read("olist_customers_dataset.csv")
    orders_raw = read("olist_orders_dataset.csv")
    items_raw = read("olist_order_items_dataset.csv")
    pays_raw = read("olist_order_payments_dataset.csv")
    reviews_raw = read("olist_order_reviews_dataset.csv")
    products_raw = read("olist_products_dataset.csv")
    sellers_raw = read("olist_sellers_dataset.csv")
    cats_raw = read("product_category_name_translation.csv")

    # ---- customers: one row per real person --------------------------------
    order_cust_to_person = {}
    person_locations = defaultdict(Counter)
    for r in cust_raw:
        order_cust_to_person[r["customer_id"]] = r["customer_unique_id"]
        person_locations[r["customer_unique_id"]][(r["customer_city"], r["customer_state"])] += 1
    person_id = IdMap()
    # sort so IDs are deterministic
    for p in sorted(person_locations):
        person_id(p)
    con.executemany(
        "INSERT INTO customers VALUES (?,?,?)",
        [
            (person_id(p), loc.most_common(1)[0][0][0], loc.most_common(1)[0][0][1])
            for p, loc in sorted(person_locations.items(), key=lambda kv: person_id(kv[0]))
        ],
    )

    # ---- sellers -------------------------------------------------------------
    seller_id = IdMap()
    con.executemany(
        "INSERT INTO sellers VALUES (?,?,?)",
        [(seller_id(r["seller_id"]), r["seller_city"], r["seller_state"])
         for r in sorted(sellers_raw, key=lambda r: r["seller_id"])],
    )

    # ---- categories ------------------------------------------------------------
    con.executemany(
        "INSERT INTO category_translation VALUES (?,?)",
        [(r["product_category_name"], r["product_category_name_english"]) for r in cats_raw],
    )

    # ---- products ----------------------------------------------------------------
    product_id = IdMap()
    con.executemany(
        "INSERT INTO products VALUES (?,?,?,?)",
        [
            (product_id(r["product_id"]), none_if_empty(r["product_category_name"]),
             num(r["product_photos_qty"], int), num(r["product_weight_g"], int))
            for r in sorted(products_raw, key=lambda r: r["product_id"])
        ],
    )

    # ---- orders ------------------------------------------------------------------
    order_id = IdMap()
    orders_sorted = sorted(orders_raw, key=lambda r: (r["order_purchase_timestamp"], r["order_id"]))
    con.executemany(
        "INSERT INTO orders VALUES (?,?,?,?,?,?,?,?)",
        [
            (order_id(r["order_id"]), person_id(order_cust_to_person[r["customer_id"]]),
             r["order_status"], r["order_purchase_timestamp"], none_if_empty(r["order_approved_at"]),
             none_if_empty(r["order_delivered_carrier_date"]),
             none_if_empty(r["order_delivered_customer_date"]),
             none_if_empty(r["order_estimated_delivery_date"]))
            for r in orders_sorted
        ],
    )

    # ---- order_items ---------------------------------------------------------------
    con.executemany(
        "INSERT INTO order_items VALUES (?,?,?,?,?,?)",
        [
            (order_id(r["order_id"]), int(r["order_item_id"]), product_id(r["product_id"]),
             seller_id(r["seller_id"]), float(r["price"]), float(r["freight_value"]))
            for r in items_raw
        ],
    )

    # ---- payments ------------------------------------------------------------------------
    con.executemany(
        "INSERT INTO payments VALUES (?,?,?,?,?)",
        [
            (order_id(r["order_id"]), int(r["payment_sequential"]), r["payment_type"],
             int(r["payment_installments"]), float(r["payment_value"]))
            for r in pays_raw
        ],
    )

    # ---- reviews (duplicates kept on purpose) ------------------------------------------------
    review_id = IdMap()
    con.executemany(
        "INSERT INTO reviews VALUES (?,?,?,?,?,?)",
        [
            (review_id(r["review_id"]), order_id(r["order_id"]), int(r["review_score"]),
             0 if none_if_empty(r["review_comment_message"]) is None else 1,
             r["review_creation_date"], none_if_empty(r["review_answer_timestamp"]))
            for r in reviews_raw
        ],
    )

    con.commit()
    con.execute("VACUUM")
    for t in ["customers", "orders", "order_items", "payments", "reviews", "products",
              "sellers", "category_translation"]:
        print(t, con.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0])
    con.close()
    print("size MB", round(os.path.getsize(DB) / 1e6, 1))


if __name__ == "__main__":
    main()
