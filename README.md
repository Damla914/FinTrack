# FinTrack – Financial Analytics with SQL & Power BI

FinTrack is an end-to-end financial analytics project built on a simulated retail bank. It covers relational database design in MySQL, rule-based synthetic data generation in Python, SQL analysis from fundamentals to multi-step CTEs, and (in progress) interactive Power BI dashboards.

> All data is synthetic and generated with Python and Faker. No real customer or financial information is used.

---

## Highlights

- **5-table relational model** (customers, accounts, transactions, loans, payments) with foreign keys, `CHECK` constraints and indexing.
- **Realistic synthetic data (28,000 rows):** weighted category distributions, business rules between tables and consistent dates. The data is not uniformly random.
- **14 SQL scripts**, each query documented with the business question it answers.
- **Data quality checks:** orphan records, NULL profiling, duplicates, business-rule violations and outliers.

---

## Database Design

![FinTrack ER Diagram](er_diagram/FinTrack_ER_Diagram.drawio.png)

| Table | Description | Rows |
|---|---|---:|
| `customers` | Demographics, city, monthly income, registration date, status | 1,000 |
| `accounts` | Account type (checking / savings / investment), balance, currency, status | 1,500 |
| `transactions` | Type, amount, date, channel, merchant category, status | 20,000 |
| `loans` | Loan type, amount, interest rate, start and due dates, status | 500 |
| `payments` | Loan payment amount, date, status | 5,000 |

**Relationships**

- Customers → Accounts (1:N)
- Accounts → Transactions (1:N)
- Customers → Loans (1:N)
- Loans → Payments (1:N)

**Data integrity**

- Foreign keys with `ON DELETE RESTRICT` prevent orphan records.
- `CHECK` constraints restrict every status and type column to a fixed set of values. For example, `transactions.status` only allows `successful`, `pending` and `failed`.
- Business-rule constraints:
  - Amounts must be positive.
  - `due_date > start_date`.
  - `merchant_category` may only be filled for `expense` transactions.
- Index on `transactions.transaction_date` for date-based filtering and grouping.

---

## Synthetic Data Generation

The generator (`data_generation/`) builds the data table by table. Every rule below is enforced so that analyses produce meaningful results:

| Rule | Implementation |
|---|---|
| Realistic distributions | Weighted choices, e.g. transactions are ~90% successful, ~7% failed and ~3% pending; mobile and POS are the most used channels |
| Right-skewed income | Monthly income follows a triangular distribution (15K–150K TRY, mode 30K) |
| Valid customer age | Customers are 18–75 years old at registration |
| Date consistency | Accounts and loans open after the customer registers; transactions occur after the account opens |
| Type-specific amounts | Transaction and loan amounts depend on their type, e.g. housing loans are larger than personal loans |
| Loan status matches dates | Loans past their due date are `closed` or `defaulted`, never `active` |
| Realistic repayments | Payments are monthly installments; total repayments never exceed the loan amount |
| Risk behaviour | Defaulted loans have a much higher share of failed payments |
| Pending only when recent | `pending` payments only appear within the last 30 days |

The script is **idempotent**: it reads current row counts and only inserts the records missing to reach the target counts.

---

## SQL Analysis

| Script | Topics | Example questions |
|---|---|---|
| `01_create_database.sql` | DDL, keys, constraints, indexes | Schema setup |
| `02_basic_queries.sql` | `SELECT`, `WHERE`, `ORDER BY`, `LIMIT` | Top 10 customers by income, transactions in the last 30 days |
| `03_joins.sql` | `INNER JOIN`, `LEFT JOIN`, 3-table joins | Which customer does each transaction belong to? |
| `04_aggregation.sql` | `GROUP BY`, `HAVING`, `CASE` | Balance by account type, customers with balances above 50K |
| `05_conditional_analysis.sql` | Conditional aggregation, pivoting, ratios | Success rate %, transaction volume by channel |
| `06_customer_loan_analysis.sql` | Customer and loan portfolio analysis | Paid, pending and remaining amount per loan |
| `07_subqueries.sql` | Scalar and derived-table subqueries, `IN`, `EXISTS`, `NOT EXISTS` | Accounts with no transactions, customers without loans |
| `08_cte.sql` | CTEs, `UNION` vs `UNION ALL`, `COALESCE` | Customer balance vs. total loan |
| `09_advanced_analysis.sql` | Multiple CTEs, segmentation | Customer 360 summary, top spenders, balance segments |
| `10_date_analysis.sql` | `DATE_FORMAT`, `TIMESTAMPDIFF`, `DATEDIFF`, `INTERVAL` | Monthly volume, weekday and time-of-day patterns, age groups, loans due in 90 days |
| `11_window_functions.sql` | `ROW_NUMBER`, `RANK`, `NTILE`, running totals, moving averages, `LAG`/`LEAD` | Top earners per city, YTD totals, month-over-month growth, payment gaps |
| `12_data_quality.sql` | NULL profiling, business-rule checks, string/type functions, `EXPLAIN` and indexing | Rule-violation report, outliers, index vs. full table scan |
| `13_business_analysis.sql` | RFM segmentation, cohort retention, loan risk, channel and category behaviour | Which valuable customers are at risk? Does default rate rise with debt burden? |
| `14_powerbi_views.sql` | Views, star schema (2 dimensions, 3 facts), row-count validation | Reporting layer for Power BI |

---

## Getting Started

**Requirements:** MySQL 8.0.16+ (required for `CHECK` constraints) and Python 3.10+

```bash
# 1. Clone the repository
git clone https://github.com/Damla914/FinTrack.git
cd FinTrack

# 2. Install dependencies
pip install -r data_generation/requirements.txt

# 3. Configure the database connection
#    Copy .env.example to .env and fill in your MySQL credentials
cp .env.example .env
```

```sql
-- 4. Create the database and tables
--    MySQL Workbench: open sql/01_create_database.sql and execute it
--    MySQL CLI:
SOURCE sql/01_create_database.sql;
```

```bash
# 5. Generate the synthetic data
python data_generation/generate_data.py
```

Then run the scripts in `sql/` in numerical order.

---

## Project Structure

```text
FinTrack/
├── data_generation/
│   ├── data_list.py          # Turkish cities, first and last names
│   ├── data_generator.py     # Row generators and business rules
│   ├── generate_data.py      # Database connection and bulk insert
│   └── requirements.txt
├── er_diagram/
│   ├── FinTrack_ER_Diagram.drawio
│   └── FinTrack_ER_Diagram.drawio.png
├── sql/
│   └── 01_ … 14_*.sql        # Schema, analysis, data quality and reporting views
├── .env.example              # Database connection template
├── .gitignore
└── README.md
```

---

## Tech Stack

- **Database:** MySQL 8
- **Language:** SQL, Python
- **Data generation:** Faker, mysql-connector-python, python-dotenv
- **Visualization:** Power BI (in progress)

---

## Roadmap

- [x] Relational database design and constraints
- [x] Rule-based synthetic data generation
- [x] SQL fundamentals, joins, aggregation, subqueries, CTEs
- [x] Date functions and window functions (`ROW_NUMBER`, `RANK`, `LAG`/`LEAD`, running totals)
- [x] Data quality validation and query performance (`EXPLAIN`, indexes)
- [x] Business analyses: RFM segmentation, cohort retention, loan default risk
- [x] Analytical views (star schema) as the Power BI data source
- [ ] Power BI dashboard: overview, customer and loan pages, DAX measures, drill-through
