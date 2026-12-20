# Olist E-commerce Analytics: SQL project

**Course:** Business Analytics. **Role:** business analyst for an online marketplace.

**Business question:** our sales are growing fast. What is driving that growth, and what is putting it at risk?

**Live demo (runs in the browser):** https://jacedekd.github.io/olist-sql-analytics/

## 1. The business and the data

**Olist** is a Brazilian online marketplace. Thousands of small shops (*sellers*) sell products to *customers* through one website, and Olist handles payment and delivery.

**Dataset:** *Brazilian E-Commerce Public Dataset by Olist* (Kaggle, licence CC BY-NC-SA 4.0). It contains real, anonymised orders from **September 2016 to October 2018**: about 99k orders, 96k customers, 3k sellers and 33k products.
Source: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce

The database is **SQLite** and has 8 related tables.

```
customers 1──* orders 1──* order_items *──1 products *──1 category_translation
                 │  │            │
                 │  │            *──1 sellers
                 │  └──* payments
                 └─────* reviews
```

| Table | Rows | One row = | Key columns |
|---|---|---|---|
| customers | 96,096 | a customer (person) | customer_id, customer_city, customer_state |
| orders | 99,441 | an order | order_id, customer_id, order_status, purchase / delivered / estimated dates |
| order_items | 112,650 | a product line in an order | order_id, order_item_id, product_id, seller_id, price, freight_value |
| payments | 103,886 | a payment for an order | order_id, payment_type, payment_installments, payment_value |
| reviews | 99,224 | a customer review | review_id, order_id, review_score (1–5) |
| products | 32,951 | a product | product_id, product_category_name, weight |
| sellers | 3,095 | a shop | seller_id, seller_city, seller_state |
| category_translation | 71 | a category | Portuguese name → English name |

**How the original data was prepared** (`scripts/build_db.py`):
1. The 32-character text IDs were replaced with short integer IDs. All links between tables stay the same.
2. The original data gives a customer a new id for every order. Here one row means one real person, so repeat buyers can be counted.
3. Free-text review comments (in Portuguese) were replaced with a 0/1 flag, `has_comment`.
4. Missing values and duplicates were **kept on purpose**, so the data checks can find them.

## 2. How to run the queries (no installation needed)

### Option A (recommended): `SQL_Workbench.html`
1. Double-click **`SQL_Workbench.html`**. It opens in Chrome, Safari, Edge or Firefox.
   The database and the SQLite engine (sql.js) are inside this one file, so it **works offline**. Loading takes about 2 seconds.
2. Choose a query from the menu **"Open a project query…"**. It loads and runs at once.
3. To write your own query, type it in the editor and press **Run** (or **Ctrl/⌘ + Enter**).
   If you select part of the text, only the selected part runs.
4. The left panel lists all tables. Click a table to see its columns, and click a column to insert its name into the editor.
5. **Download CSV** saves any result as a CSV file.

### Option B: online SQLite editor
Open https://sqliteonline.com, choose **File → Open DB**, select `data/ecommerce.db`, then paste queries from the `sql/` folder.

### Option C: terminal (macOS ships with sqlite3)
```bash
sqlite3 -header -column data/ecommerce.db < sql/02_business_questions.sql
```

## 3. Project files

| File | What is inside |
|---|---|
| `SQL_Workbench.html` | Browser SQL tool with the database inside |
| `data/ecommerce.db` | SQLite database |
| `sql/00_schema.sql` | Table structure (CREATE TABLE) with comments |
| `sql/01_data_quality.sql` | 10 checks: missing values, duplicates, broken links, odd values |
| `sql/02_business_questions.sql` | 8 manager questions (Q1–Q8) with SQL answers |
| `sql/03_kpis.sql` | 5 KPIs with explanations |
| `sql/04_summary_report.sql` | Summary report: KPI table for 2017 vs 2018, and a quarterly scorecard |
| `Manager_Memo.docx` | Memo for the manager: findings, recommendations, limits |
| `scripts/` | Rebuild the database, the HTML tool and the memo from the original CSV files |

## 4. Data quality checks (`sql/01_data_quality.sql`)

| Check | Result | Decision |
|---|---|---|
| Missing delivery date | 2,965 orders | Almost all are not delivered (shipped, canceled…). Only 8 are "delivered" with no date, and those are excluded from delivery-time calculations. |
| Missing approval / carrier date | 160 / 1,783 orders | Not used in the analysis. |
| Products without category | 610 (plus 13 with no English name) | Shown as `unknown` (or the Portuguese name) with `COALESCE`. |
| Duplicated review_id | 789 IDs (814 extra rows) | Reviews are first averaged **per order** (`GROUP BY order_id`), so an order is never counted twice. |
| Orders with more than one review | 547 orders | Same as above. |
| Duplicate orders / customers / order lines | 0 | Protected by primary keys. |
| Orders with no items | 775 (canceled/unavailable) | Not counted as sales. |
| `not_defined` payment type, zero payments | 3 and 9 | Too small to matter. They are filtered out by `HAVING COUNT(*) >= 100` in Q7. |
| Incomplete months | 2016-09/12 and 2018-09/10 have under 400 orders | Monthly trend uses full months only, Jan 2017 to Aug 2018. |

**Analysis rules:** revenue = `SUM(order_items.price)` of **delivered** orders, in BRL (Brazilian real). Freight is not revenue. An order is *late* when `order_delivered_customer_date > order_estimated_delivery_date`.

## 5. Business questions (`sql/02_business_questions.sql`)

| # | Manager's question | SQL techniques | Main answer |
|---|---|---|---|
| Q1 | Are our sales growing? Show revenue and orders by month, with growth vs the previous month. | CTE, GROUP BY, `LAG` | Revenue rose from 112k (Jan 2017) to about 840–980k a month in 2018. Peak in Nov 2017 (Black Friday). |
| Q2 | Which categories make the most money, and what is their share? | 4-table JOIN, `COALESCE`, `SUM() OVER`, `RANK` | Health & beauty 9.3%, watches 8.8%, bed & bath 7.7%. The top 10 categories make 62% of revenue. |
| Q3 | Which states are our biggest markets, and how fast do we deliver there? | JOIN, HAVING, `julianday` | SP = 38% of revenue, 8.8 days delivery. RJ is 13.5% late, MA 19.6% late. |
| Q4 | Do late deliveries hurt satisfaction? | 2 CTEs, CASE, LEFT JOIN, window share | Late (8.1% of orders): score 2.57 and 54% negative. On time: 4.29 and 9% negative. |
| Q5 | Do customers come back? | `ROW_NUMBER`, `LAG` with `PARTITION BY` | Only 3.0% order again, after 81 days on average. |
| Q6 | How much do we depend on the biggest sellers? | `NTILE(10)` | The top 10% of sellers make 67% of revenue. |
| Q7 | How do customers pay? Do installments mean bigger orders? | CTE, CASE groups, window share | Credit card 77%. 6+ installments: BRL 304 per order vs 101 for one payment. |
| Q8 | Which big categories have the unhappiest customers? Is it delivery? | 3 CTEs, HAVING | Office furniture scores 3.65 with a normal late rate, so the problem is the product. |

## 6. KPIs (`sql/03_kpis.sql`)

1. **Revenue and Average Order Value**: BRL 13.2 M, AOV BRL 137. Revenue is the size of the business; AOV shows how much one order brings.
2. **On-time delivery rate**: 91.9%. The share of orders delivered by the promised date. It is the main driver of customer satisfaction.
3. **Average review score / negative review rate**: 4.09 and 14.6%. Measures customer satisfaction.
4. **Repeat customer rate**: 3.0%. The share of customers with 2 or more orders. It measures loyalty.
5. **Lost order rate**: 1.24%. The share of orders that were canceled or unavailable, which means lost revenue.

## 7. Summary report (`sql/04_summary_report.sql`)

**Report A** puts all KPIs in one table and compares **Jan–Aug 2017** with **Jan–Aug 2018**. It uses several CTEs, `UNION ALL`, and pivoting with `MAX(CASE …)`.

| Metric | Jan–Aug 2017 | Jan–Aug 2018 | Change |
|---|---|---|---|
| Delivered orders | 21,998 | 52,783 | +139.9% |
| Revenue, BRL | 2.99 M | 7.22 M | +141.1% |
| Average order value, BRL | 136.08 | 136.75 | +0.5% |
| On-time delivery, % | 95.8 | 90.6 | −5.2 p.p. |
| Average review score | 4.23 | 4.14 | −2.2% |
| Lost orders, % | 1.77 | 0.85 | −0.9 p.p. |

**Report B** is a quarterly scorecard: revenue growth (`LAG`), AOV, on-time %, and average score per quarter.

## 8. Rebuild everything from the original CSV (optional)

Download the CSV files from Kaggle into `raw_csv/`, then run:
```bash
python3 scripts/build_db.py
```
```bash
python3 scripts/build_sql_tool.py
```
```bash
pip install python-docx && python3 scripts/make_memo.py
```
