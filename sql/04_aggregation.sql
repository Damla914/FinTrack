-- =============================================================
-- 04 · Gruplama: GROUP BY, HAVING, CASE
-- =============================================================
USE fintrack;

-- Soru: Hesap türüne göre hesap sayısı ve toplam bakiye nedir?
SELECT
    account_type,
    COUNT(*) AS account_count,
    SUM(balance) AS total_balance
FROM accounts
GROUP BY account_type
ORDER BY total_balance DESC;

-- Soru: Her müşterinin kaç hesabı var?
SELECT
    customer_id,
    COUNT(*) AS account_count
FROM accounts
GROUP BY customer_id
ORDER BY account_count DESC;

-- Soru: İşlem türüne göre ortalama işlem tutarı nedir?
SELECT
    transaction_type,
    ROUND(AVG(amount), 2) AS average_amount
FROM transactions
GROUP BY transaction_type;

-- Soru: Toplam bakiyesi 50.000 TL'yi aşan müşteriler kimler?
-- HAVING, gruplama sonrası filtre uygular (WHERE gruplamadan önce çalışır).
SELECT
    customer_id,
    SUM(balance) AS total_balance
FROM accounts
GROUP BY customer_id
HAVING SUM(balance) > 50000
ORDER BY total_balance DESC;

-- Soru: İşlemler tutara göre hangi kategoriye giriyor?
SELECT
    transaction_id,
    amount,
    CASE
        WHEN amount >= 5000 THEN 'High Amount'
        WHEN amount >= 1000 THEN 'Medium Amount'
        ELSE 'Low Amount'
    END AS amount_category
FROM transactions;

-- Soru: İşlem türüne göre toplam ve başarılı işlem sayısı / tutarı nedir?
SELECT
    transaction_type,
    COUNT(*) AS total_transactions,
    SUM(CASE WHEN status = 'successful' THEN 1 ELSE 0 END) AS successful_transactions,
    SUM(CASE WHEN status = 'successful' THEN amount ELSE 0 END) AS successful_amount
FROM transactions
GROUP BY transaction_type;
