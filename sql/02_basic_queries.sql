-- =============================================================
-- 02 · Temel sorgular: SELECT, WHERE, ORDER BY, temel fonksiyonlar
-- =============================================================
USE fintrack;

-- Soru: İstanbul'da yaşayan müşteriler kimler?
SELECT first_name, last_name, city
FROM customers
WHERE city = 'İstanbul';

-- Soru: Aylık geliri 45.000 TL ve üzeri olan müşteriler kimler?
SELECT first_name, last_name, monthly_income
FROM customers
WHERE monthly_income >= 45000;

-- Soru: Geliri en yüksek 10 müşteri kim?
SELECT first_name, last_name, monthly_income
FROM customers
ORDER BY monthly_income DESC
LIMIT 10;

-- Soru: Toplam müşteri sayısı, toplam ve ortalama hesap bakiyesi nedir?
SELECT COUNT(*) AS total_customers
FROM customers;

SELECT
    SUM(balance) AS total_balance,
    ROUND(AVG(balance), 2) AS avg_balance
FROM accounts;

-- Soru: Aktif ve pasif müşteri sayıları nedir?
SELECT status, COUNT(*) AS customer_count
FROM customers
GROUP BY status;

-- Soru: Başarısız işlemler hangileri?
SELECT transaction_id, transaction_type, amount, status
FROM transactions
WHERE status = 'failed';

-- Soru: Son 30 günde yapılan işlemler hangileri?
SELECT transaction_id, transaction_date, amount, status
FROM transactions
WHERE transaction_date >= NOW() - INTERVAL 30 DAY
ORDER BY transaction_date DESC;
