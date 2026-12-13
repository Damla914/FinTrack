-- =============================================================
-- 03 · JOIN: tabloları birleştirme
-- =============================================================
USE fintrack;

-- Soru: Her müşterinin hesapları ve bakiyeleri nedir? (sadece hesabı olanlar)
SELECT c.first_name, c.last_name, a.account_id, a.account_type, a.balance
FROM customers c
INNER JOIN accounts a
    ON c.customer_id = a.customer_id;

-- Soru: Hesabı olmayanlar dahil tüm müşteriler ve hesapları
-- LEFT JOIN: hesabı olmayan müşteride account_id ve balance NULL gelir.
SELECT c.customer_id, c.first_name, c.last_name, a.account_id, a.balance
FROM customers c
LEFT JOIN accounts a
    ON c.customer_id = a.customer_id;

-- Soru: İstanbul'daki müşterilerin hesap bakiyeleri
SELECT c.first_name, c.last_name, c.city, a.balance
FROM customers c
LEFT JOIN accounts a
    ON c.customer_id = a.customer_id
WHERE c.city = 'İstanbul';

-- Soru: Her işlemin hangi müşteriye ait olduğu (3 tablo JOIN)
SELECT
    t.transaction_id,
    c.first_name,
    c.last_name,
    a.account_type,
    t.transaction_type,
    t.amount,
    t.transaction_date
FROM transactions t
INNER JOIN accounts a
    ON t.account_id = a.account_id
INNER JOIN customers c
    ON a.customer_id = c.customer_id
ORDER BY t.transaction_date DESC
LIMIT 100;
