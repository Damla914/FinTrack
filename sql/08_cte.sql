-- =============================================================
-- 08 · CTE (WITH) ve küme işlemleri (UNION / UNION ALL)
-- =============================================================
USE fintrack;

-- Soru: Her müşterinin toplam bakiyesi (büyükten küçüğe)
WITH customer_balances AS (
    SELECT customer_id, SUM(balance) AS total_balance
    FROM accounts
    GROUP BY customer_id
)
SELECT *
FROM customer_balances
ORDER BY total_balance DESC;

-- Soru: Toplam bakiyesi ortalamanın üzerinde olan müşteriler
-- (07'deki türetilmiş tablo sorgusunun CTE ile daha okunur hali)
WITH customer_balances AS (
    SELECT customer_id, SUM(balance) AS total_balance
    FROM accounts
    GROUP BY customer_id
)
SELECT customer_id, total_balance
FROM customer_balances
WHERE total_balance > (
    SELECT AVG(total_balance)
    FROM customer_balances
)
ORDER BY total_balance DESC;

-- Soru: Müşterilerin toplam bakiyesi ile toplam kredi tutarı yan yana
-- Kredisi olmayan müşteride total_loan NULL gelir; COALESCE ile 0 yapılır.
-- (MySQL'de IFNULL(l.total_loan, 0) aynı işi yapar; COALESCE standart SQL'dir.)
WITH customer_balances AS (
    SELECT customer_id, SUM(balance) AS total_balance
    FROM accounts
    GROUP BY customer_id
),
customer_loans AS (
    SELECT customer_id, SUM(loan_amount) AS total_loan
    FROM loans
    GROUP BY customer_id
)
SELECT
    cb.customer_id,
    cb.total_balance,
    COALESCE(cl.total_loan, 0) AS total_loan
FROM customer_balances cb
LEFT JOIN customer_loans cl
    ON cb.customer_id = cl.customer_id
ORDER BY cb.total_balance DESC;

-- Soru: Kredisi olan VEYA yatırım hesabı olan müşteriler
-- UNION tekrarları siler: iki koşulu da sağlayan müşteri bir kez gelir.
SELECT customer_id FROM loans
UNION
SELECT customer_id FROM accounts WHERE account_type = 'investment';

-- UNION ALL tekrarları silmez: aynı müşteri birden çok kez gelebilir.
-- İki sorgunun satır sayısını karşılaştırarak farkı gör.
SELECT customer_id FROM loans
UNION ALL
SELECT customer_id FROM accounts WHERE account_type = 'investment';
