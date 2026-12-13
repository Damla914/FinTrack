-- =============================================================
-- 09 · İleri analiz: çoklu CTE, müşteri özeti, segmentasyon
-- =============================================================
USE fintrack;

-- Soru: Müşteri özeti: bakiye, hesap sayısı, kredi tutarı, kredi sayısı
WITH customer_balances AS (
    SELECT
        customer_id,
        SUM(balance) AS total_balance,
        COUNT(*) AS account_count
    FROM accounts
    GROUP BY customer_id
),
customer_loans AS (
    SELECT
        customer_id,
        SUM(loan_amount) AS total_loan,
        COUNT(*) AS loan_count
    FROM loans
    GROUP BY customer_id
)
SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    COALESCE(cb.total_balance, 0) AS total_balance,
    COALESCE(cb.account_count, 0) AS account_count,
    COALESCE(cl.total_loan, 0) AS total_loan,
    COALESCE(cl.loan_count, 0) AS loan_count
FROM customers c
LEFT JOIN customer_balances cb
    ON c.customer_id = cb.customer_id
LEFT JOIN customer_loans cl
    ON c.customer_id = cl.customer_id;

-- Soru: En çok harcama yapan 10 müşteri kim?
-- Sadece başarılı harcamalar (expense) sayılır; gelir ve transferler hariç.
SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    SUM(t.amount) AS total_spent
FROM customers c
INNER JOIN accounts a
    ON c.customer_id = a.customer_id
INNER JOIN transactions t
    ON a.account_id = t.account_id
WHERE t.status = 'successful'
  AND t.transaction_type = 'expense'
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY total_spent DESC
LIMIT 10;

-- Soru: Her kredinin başarılı ve başarısız ödeme sayısı nedir?
SELECT
    l.loan_id,
    l.loan_type,
    l.status AS loan_status,
    SUM(CASE WHEN p.payment_status = 'completed' THEN 1 ELSE 0 END) AS completed_count,
    SUM(CASE WHEN p.payment_status = 'failed'    THEN 1 ELSE 0 END) AS failed_count
FROM loans l
LEFT JOIN payments p
    ON l.loan_id = p.loan_id
GROUP BY l.loan_id, l.loan_type, l.status
ORDER BY l.loan_id;

-- Soru: Müşteriler toplam bakiyeye göre hangi segmentte?
WITH customer_balances AS (
    SELECT customer_id, SUM(balance) AS total_balance
    FROM accounts
    GROUP BY customer_id
)
SELECT
    customer_id,
    total_balance,
    CASE
        WHEN total_balance < 10000 THEN 'Low Balance'
        WHEN total_balance <= 50000 THEN 'Medium Balance'
        ELSE 'High Balance'
    END AS customer_segment
FROM customer_balances;

-- Soru: Her segmentte kaç müşteri var?
WITH customer_balances AS (
    SELECT customer_id, SUM(balance) AS total_balance
    FROM accounts
    GROUP BY customer_id
)
SELECT
    CASE
        WHEN total_balance < 10000 THEN 'Low Balance'
        WHEN total_balance <= 50000 THEN 'Medium Balance'
        ELSE 'High Balance'
    END AS customer_segment,
    COUNT(*) AS customer_count
FROM customer_balances
GROUP BY customer_segment
ORDER BY customer_count DESC;
