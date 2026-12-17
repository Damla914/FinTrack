-- =============================================================
-- 10 · Tarih fonksiyonları
-- Öğrenilecek: DATE_FORMAT, YEAR, MONTH, HOUR, DAYOFWEEK, WEEKDAY,
--              CURDATE, NOW, DATEDIFF, TIMESTAMPDIFF, DATE_ADD / INTERVAL
-- Kural: Sadece başarılı işlemler istenen yerde WHERE status = 'successful' kullan.
-- =============================================================
USE fintrack;

-- Her ay (YYYY-MM) kaç başarılı işlem yapılmış ve toplam tutar ne?

SELECT
    DATE_FORMAT(transaction_date, '%Y-%m') AS transaction_month,
    COUNT(*) AS successful_transactions,
    SUM(amount) AS total_amount
FROM transactions
WHERE status = 'successful'
GROUP BY transaction_month
ORDER BY transaction_month;


-- Haftanın günlerine göre işlem sayısı nedir?
SELECT
    WEEKDAY(transaction_date) AS weekday_no,
    DAYNAME(transaction_date) AS day_name,
    COUNT(*) AS total_transactions
FROM transactions
GROUP BY weekday_no, day_name
ORDER BY weekday_no;


-- İşlemler günün hangi saat dilimlerinde yoğunlaşıyor?
SELECT
    CASE
        WHEN HOUR(transaction_date) BETWEEN 0 AND 5   THEN 'Gece'
        WHEN HOUR(transaction_date) BETWEEN 6 AND 11  THEN 'Sabah'
        WHEN HOUR(transaction_date) BETWEEN 12 AND 17 THEN 'Öğleden Sonra'
        ELSE 'Akşam'
    END AS time_slot,
    COUNT(*) AS total_transactions,
    ROUND(AVG(amount), 2) AS average_amount
FROM transactions
GROUP BY time_slot
ORDER BY MIN(HOUR(transaction_date));


-- Müşterilerin bugünkü yaşına göre yaş grubu dağılımı nedir?
WITH customer_ages AS (
    SELECT
        customer_id,
        monthly_income,
        TIMESTAMPDIFF(YEAR, birth_date, CURDATE()) AS age
    FROM customers
)
SELECT
    CASE
        WHEN age BETWEEN 18 AND 25 THEN '18-25'
        WHEN age BETWEEN 26 AND 35 THEN '26-35'
        WHEN age BETWEEN 36 AND 50 THEN '36-50'
        ELSE '51+'
    END AS age_group,
    COUNT(*) AS customer_count,
    ROUND(AVG(monthly_income), 2) AS avg_monthly_income
FROM customer_ages
GROUP BY age_group
ORDER BY age_group;



-- Her yıl kaç yeni müşteri kayıt olmuş?
SELECT 
    YEAR(registration_date) AS year,
    COUNT(customer_id) AS total_customer
FROM customers
GROUP BY year
ORDER BY year DESC;


-- Önümüzdeki 90 gün içinde vadesi dolacak aktif krediler hangileri?
SELECT
    l.loan_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    l.loan_amount,
    l.due_date,
    DATEDIFF(l.due_date, CURDATE()) AS days_to_due
FROM loans l
INNER JOIN customers c
    ON l.customer_id = c.customer_id
WHERE l.status = 'active'
  AND l.due_date BETWEEN CURDATE() AND CURDATE() + INTERVAL 90 DAY
ORDER BY days_to_due;


-- Her kredinin vadesi kaç ay? Kredi türüne göre ortalama vade (ay) nedir?

-- Her kredinin vadesi (ay)
SELECT
    loan_id,
    loan_type,
    start_date,
    due_date,
    TIMESTAMPDIFF(MONTH, start_date, due_date) AS term_months
FROM loans;

-- Kredi türüne göre ortalama vade (ay)
SELECT
    loan_type,
    COUNT(*) AS loan_count,
    ROUND(AVG(TIMESTAMPDIFF(MONTH, start_date, due_date)), 1) AS avg_term_months
FROM loans
GROUP BY loan_type
ORDER BY avg_term_months DESC;


-- Müşteriler kayıt olduktan ortalama kaç gün sonra ilk hesaplarını açıyor?
WITH first_accounts AS (
    SELECT
        customer_id,
        MIN(open_date) AS first_open_date
    FROM accounts
    GROUP BY customer_id
)
SELECT
    COUNT(*) AS customer_count,
    ROUND(AVG(DATEDIFF(fa.first_open_date, c.registration_date)), 1) AS avg_days_to_first_account,
    MIN(DATEDIFF(fa.first_open_date, c.registration_date)) AS min_days,
    MAX(DATEDIFF(fa.first_open_date, c.registration_date)) AS max_days
FROM customers c
INNER JOIN first_accounts fa
    ON c.customer_id = fa.customer_id;

