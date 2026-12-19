-- =============================================================
-- 07 · Alt sorgular: IN, EXISTS, NOT EXISTS, türetilmiş tablo
-- =============================================================
USE fintrack;

-- Not: Kayıt sayısı ve sahipsiz kayıt kontrolleri 12_data_quality.sql dosyasına taşındı.

-- Soru: Bakiyesi ortalama bakiyenin üzerinde olan hesaplar
SELECT account_id, customer_id, account_type, balance
FROM accounts
WHERE balance > (
    SELECT AVG(balance)
    FROM accounts
)
ORDER BY balance DESC;

-- Soru: Tutarı ortalama kredi tutarının üzerinde olan krediler ve sahipleri
SELECT
    l.loan_id,
    c.customer_id,
    c.first_name,
    c.last_name,
    l.loan_type,
    l.loan_amount
FROM loans l
INNER JOIN customers c
    ON l.customer_id = c.customer_id
WHERE l.loan_amount > (
    SELECT AVG(loan_amount)
    FROM loans
)
ORDER BY l.loan_amount DESC;

-- Soru: Kredisi olan müşterilerin hesapları
SELECT account_id, customer_id, account_type, balance
FROM accounts
WHERE customer_id IN (
    SELECT customer_id
    FROM loans
)
ORDER BY customer_id;

-- Soru: Hiç işlem yapılmamış hesaplar
SELECT a.account_id, a.account_type, a.balance
FROM accounts a
WHERE NOT EXISTS (
    SELECT 1
    FROM transactions t
    WHERE t.account_id = a.account_id
);

-- Soru: En az bir başarılı ödemesi olan krediler
SELECT l.loan_id, l.loan_type, l.loan_amount
FROM loans l
WHERE EXISTS (
    SELECT 1
    FROM payments p
    WHERE p.loan_id = l.loan_id
      AND p.payment_status = 'completed'
);

-- Soru: Hiç hesabı olmayan müşteriler
SELECT c.customer_id, c.first_name, c.last_name
FROM customers c
WHERE NOT EXISTS (
    SELECT 1
    FROM accounts a
    WHERE a.customer_id = c.customer_id
);

-- Soru: Kredisi olmayan müşteriler
-- Not: NOT IN, alt sorguda NULL varsa hiç satır döndürmez. loans.customer_id
-- NOT NULL olduğu için burada güvenli; genelde NOT EXISTS tercih edilir.
SELECT c.customer_id, c.first_name, c.last_name
FROM customers c
WHERE c.customer_id NOT IN (
    SELECT l.customer_id
    FROM loans l
);

-- Soru: Toplam bakiyesi, müşteri başına ortalama toplam bakiyenin üzerinde olanlar
-- (FROM içinde alt sorgu = türetilmiş tablo; aynı sorgunun CTE hali 08'de)
SELECT
    customer_id,
    SUM(balance) AS total_balance
FROM accounts
GROUP BY customer_id
HAVING SUM(balance) > (
    SELECT AVG(cb.total_balance)
    FROM (
        SELECT customer_id, SUM(balance) AS total_balance
        FROM accounts
        GROUP BY customer_id
    ) AS cb
)
ORDER BY total_balance DESC;
