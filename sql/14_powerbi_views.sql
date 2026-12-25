-- =============================================================
-- 14 · Power BI için VIEW'lar
-- VIEW: Kaydedilmiş bir SELECT sorgusu. Tablo gibi sorgulanır ama veri tutmaz;
--       her çağrıldığında altındaki sorgu çalışır.
-- Power BI ham tablolara değil bu view'lara bağlanır; yaş, gelir grubu ve
-- flag gibi hesaplamalar tek yerde durur.
--
-- Yıldız şema:
--   dim_  (boyut) → kim / ne: müşteri, hesap. Her satırda tekil anahtar.
--   fact_ (olay)  → ne oldu, ne kadar: işlem, kredi, ödeme.
-- Tarih tablosu Power BI'da DAX CALENDAR ile oluşturulacak.
-- =============================================================
USE fintrack;

-- View 1: Müşteri boyutu (müşteri başına tek satır)
CREATE OR REPLACE VIEW vw_dim_customer AS
WITH customer_ages AS (
    SELECT
        customer_id,
        CONCAT(first_name, ' ', last_name) AS full_name,
        city,
        birth_date,
        TIMESTAMPDIFF(YEAR, birth_date, CURDATE()) AS age,
        monthly_income,
        registration_date,
        status
    FROM customers
)
SELECT
    customer_id,
    full_name,
    city,
    birth_date,
    age,
    CASE
        WHEN age IS NULL THEN 'Unknown'
        WHEN age <= 25 THEN '18-25'
        WHEN age <= 35 THEN '26-35'
        WHEN age <= 50 THEN '36-50'
        ELSE '51+'
    END AS age_group,
    monthly_income,
    CASE
        WHEN monthly_income IS NULL THEN 'Unknown'
        WHEN monthly_income < 40000 THEN 'Low'
        WHEN monthly_income < 80000 THEN 'Medium'
        ELSE 'High'
    END AS income_group,
    registration_date,
    status
FROM customer_ages;

-- View 2: Hesap boyutu (hesap başına tek satır)
CREATE OR REPLACE VIEW vw_dim_account AS
SELECT
    account_id,
    customer_id,
    account_type,
    balance,
    currency,
    open_date,
    status
FROM accounts;

-- View 3: İşlemler (işlem başına tek satır)
-- signed_amount: income +, expense ve transfer -. Veride transferin yönü
-- tutulmadığı için bütün transferler hesaptan çıkan para kabul edilir.
-- Başarısız işlemler de view'da durur; tutar toplarken is_successful = 1 filtrelenmeli.
CREATE OR REPLACE VIEW vw_fact_transactions AS
SELECT
    t.transaction_id,
    t.account_id,
    a.customer_id,
    DATE(t.transaction_date) AS transaction_date,
    t.transaction_date AS transaction_datetime,
    HOUR(t.transaction_date) AS transaction_hour,
    t.transaction_type,
    t.amount,
    CASE
        WHEN t.transaction_type = 'income' THEN t.amount
        ELSE -t.amount
    END AS signed_amount,
    COALESCE(t.merchant_category, 'not_applicable') AS merchant_category,
    t.channel,
    t.status,
    CASE WHEN t.status = 'successful' THEN 1 ELSE 0 END AS is_successful
FROM transactions t
INNER JOIN accounts a
    ON t.account_id = a.account_id;

-- View 4: Krediler (kredi başına tek satır)
-- Ödemeler önce kredi bazında toplanır, sonra bağlanır; böylece satır çoğalmaz.
CREATE OR REPLACE VIEW vw_fact_loans AS
WITH loan_payments AS (
    SELECT
        loan_id,
        SUM(amount) AS total_paid
    FROM payments
    WHERE payment_status = 'completed'
    GROUP BY loan_id
)
SELECT
    l.loan_id,
    l.customer_id,
    l.loan_type,
    l.loan_amount,
    l.interest_rate,
    l.start_date,
    l.due_date,
    TIMESTAMPDIFF(MONTH, l.start_date, l.due_date) AS term_months,
    l.status,
    CASE WHEN l.status = 'defaulted' THEN 1 ELSE 0 END AS is_defaulted,
    COALESCE(lp.total_paid, 0) AS total_paid,
    l.loan_amount - COALESCE(lp.total_paid, 0) AS remaining_amount
FROM loans l
LEFT JOIN loan_payments lp
    ON l.loan_id = lp.loan_id;

-- View 5: Kredi ödemeleri (ödeme başına tek satır)
CREATE OR REPLACE VIEW vw_fact_payments AS
SELECT
    p.payment_id,
    p.loan_id,
    l.customer_id,
    p.payment_date,
    p.amount,
    p.payment_status,
    CASE WHEN p.payment_status = 'completed' THEN 1 ELSE 0 END AS is_completed
FROM payments p
INNER JOIN loans l
    ON p.loan_id = l.loan_id;

-- Kontrol: Satır sayıları kaynak tabloyla aynı mı, anahtarlar tekil mi?
-- Üç sayı da her satırda eşit olmalı.
SELECT 'vw_dim_customer' AS view_name,
       (SELECT COUNT(*) FROM customers) AS source_rows,
       COUNT(*) AS view_rows,
       COUNT(DISTINCT customer_id) AS distinct_keys
FROM vw_dim_customer
UNION ALL
SELECT 'vw_dim_account', (SELECT COUNT(*) FROM accounts), COUNT(*), COUNT(DISTINCT account_id)
FROM vw_dim_account
UNION ALL
SELECT 'vw_fact_transactions', (SELECT COUNT(*) FROM transactions), COUNT(*), COUNT(DISTINCT transaction_id)
FROM vw_fact_transactions
UNION ALL
SELECT 'vw_fact_loans', (SELECT COUNT(*) FROM loans), COUNT(*), COUNT(DISTINCT loan_id)
FROM vw_fact_loans
UNION ALL
SELECT 'vw_fact_payments', (SELECT COUNT(*) FROM payments), COUNT(*), COUNT(DISTINCT payment_id)
FROM vw_fact_payments;

-- Soru: Gelir grubuna göre toplam başarılı harcama ve default oranı nedir?
-- İki fact doğrudan birbirine JOIN edilmez: 20 işlemi ve 2 kredisi olan müşteri
-- 40 satıra çıkar, tutarlar katlanır. Her fact ayrı toplanır, sonra birleştirilir.
WITH spending AS (
    SELECT
        c.income_group,
        SUM(t.amount) AS total_spent
    FROM vw_fact_transactions t
    INNER JOIN vw_dim_customer c
        ON t.customer_id = c.customer_id
    WHERE t.is_successful = 1
      AND t.transaction_type = 'expense'
    GROUP BY c.income_group
),
loan_risk AS (
    SELECT
        c.income_group,
        COUNT(*) AS loan_count,
        ROUND(100 * AVG(l.is_defaulted), 2) AS default_rate_percent
    FROM vw_fact_loans l
    INNER JOIN vw_dim_customer c
        ON l.customer_id = c.customer_id
    GROUP BY c.income_group
)
SELECT
    s.income_group,
    s.total_spent,
    r.loan_count,
    r.default_rate_percent
FROM spending s
LEFT JOIN loan_risk r
    ON s.income_group = r.income_group
ORDER BY FIELD(s.income_group, 'Low', 'Medium', 'High');

-- Oluşturulan view'ları listele
SHOW FULL TABLES WHERE Table_type = 'VIEW';
