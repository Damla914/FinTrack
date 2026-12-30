# FinTrack – Financial Analytics with SQL & Power BI

FinTrack is an end-to-end financial analytics project built on a simulated retail bank. It covers relational database design in MySQL, rule-based synthetic data generation in Python, SQL analysis from fundamentals to window functions, and an Power BI report.

> All data is synthetic and generated with Python and Faker. No real customer or financial information is used.

---

## Highlights

- **5-table relational model** (customers, accounts, transactions, loans, payments) with foreign keys, `CHECK` constraints and indexing.
- **Realistic synthetic data (28,000 rows):** weighted category distributions, business rules between tables and consistent dates. The data is not uniformly random.
- **14 SQL scripts**, each query documented with the business question it answers.
- **Data quality checks:** orphan records, NULL profiling, duplicates, business-rule violations and outliers.
- **4-page Power BI report** on a star schema, with 13 DAX measures checked against the SQL results.

---

## Database Design

![FinTrack ER Diagram](er_diagram/FinTrack_ER_Diagram.drawio.png)

| Table | Description | Rows |
|---|---|---:|
| `customers` | first name, last name, birth date, city, monthly income, registration date, status | 1,000 |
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

## Power BI Report

The report ([`powerbi/fintrack.pbix`](powerbi/fintrack.pbix)) imports the five views from `14_powerbi_views.sql` and adds a date table built in DAX. The report interface is in Turkish. In the visuals, `M` stands for million and `B` (*bin*) for thousand.

| Page | What it shows |
|---|---|
| **Genel Bakış** (Overview) | Transaction value, count and success rate, monthly trend, breakdown by type and channel |
| **Müşteri** (Customer) | Spending by city, age group, income group and merchant category |
| **Kredi** (Loans) | Loan portfolio, remaining debt, default rate by income group and loan type, payment status |
| **Müşteri Detayı** (Customer detail) | Drill-through page with one customer's profile, loans and transactions |

**Model and measures**

- One-to-many relationships with single-direction filtering, from customers and dates to transactions, loans and payments.
- 13 DAX measures, including success rate, active customers, default rate, month-over-month change and year-to-date value.
- Every measure was checked against an equivalent SQL query.

<details>
<summary><b>More screenshots</b></summary>

**Summary**

![FinTrack Power BI report – overview page](powerbi/genel-bakis.png)

**Customer**

![Customer page](powerbi/musteri.png)

**Loans**

![Loans page](powerbi/kredi.png)

**Customer detail**

![Customer detail page](powerbi/musteri-detayi.png)

</details>

---

## Key Findings

1. **Mobile is the leading channel.** It carries 41% of successful transaction value (69.4M of 170.9M TRY); branches carry only 5%.
2. **Expenses are frequent but small.** They make up 60% of transactions but only 16% of successful value.
3. **Customers aged 51+ account for 48% of spending.** This mostly reflects group size, as they are also 45% of active customers.
4. **A small group drives spending.** In the RFM analysis, "Champions" are 21% of customers and generate 34% of spending. "At Risk" customers account for another 22%, which makes them a natural retention target.
5. **Default rates differ more by loan type than by income group.** The overall rate is 8.4%, ranging from 5.7% for vehicle loans to 13.0% for education loans.

**Limitations**

- The data is synthetic, so these findings demonstrate the analysis and do not describe real banking behaviour.
- The steep growth in recent months comes from how the data was generated, not from business growth.
- The data ends on 13 December 2026, so December is a partial month.
- Default rates rest on small groups (education: 7 of 54 loans), so the differences are indicative only.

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

To explore the report, open `powerbi/fintrack.pbix` in Power BI Desktop. The data is included in the file, so no database is needed. Refreshing it requires MySQL Connector/NET and the `fintrack` database on `localhost:3307`; if yours runs elsewhere, change the server under *Data source settings*. Newly generated data will give different figures from those above.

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
├── powerbi/
│   ├── fintrack.pbix         # Power BI report
│   └── *.png                 # Report screenshots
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
- **Visualization:** Power BI, DAX

---

## Roadmap

- [x] Relational database design and constraints
- [x] Rule-based synthetic data generation
- [x] SQL fundamentals, joins, aggregation, subqueries, CTEs
- [x] Date functions and window functions (`ROW_NUMBER`, `RANK`, `LAG`/`LEAD`, running totals)
- [x] Data quality validation and query performance (`EXPLAIN`, indexes)
- [x] Business analyses: RFM segmentation, cohort retention, loan default risk
- [x] Analytical views (star schema) as the Power BI data source
- [x] Power BI dashboard: overview, customer and loan pages, DAX measures, drill-through
