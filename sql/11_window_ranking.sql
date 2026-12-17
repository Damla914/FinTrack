-- =============================================================
-- 11 · Window fonksiyonları: sıralama
-- Öğrenilecek: OVER(), PARTITION BY, ORDER BY (pencere içinde),
--              ROW_NUMBER, RANK, DENSE_RANK, NTILE
-- Not: Window fonksiyonu satırları GROUP BY gibi birleştirmez; her satır kalır,
--      yanına hesaplanan değer eklenir.
-- =============================================================
USE fintrack;

-- Soru 1: Her şehirde müşterileri gelire göre (büyükten küçüğe) sırala.
-- ROW_NUMBER, RANK ve DENSE_RANK sonuçlarını yan yana üç sütun olarak göster.
SELECT
   ROW_NUMBER() OVER (PARTITION BY city ORDER BY monthly_income DESC) AS rn,
   RANK() OVER (PARTITION BY city ORDER BY monthly_income DESC) AS r,
   DENSE_RANK() OVER (PARTITION BY city ORDER BY monthly_income DESC) AS rn,
   customer_id, 
   first_name,
   last_name,
   city,
   monthly_income 
FROM customers;


-- Soru 2: Her şehirde en yüksek gelirli 3 müşteri kim?
-- İpucu: Window fonksiyonu WHERE içinde kullanılamaz → önce CTE, sonra WHERE rn <= 3.
WITH ranked AS(
    SELECT
       ROW_NUMBER() OVER (PARTITION BY city ORDER BY monthly_income DESC) AS rn,
       first_name,
       last_name,
       city,
       monthly_income
    FROM customers
)
SELECT *
FROM ranked
WHERE rn <= 3;


-- Soru 3: Müşterileri gelirlerine göre 4 eşit gruba (çeyreklik) ayır.
-- Her çeyrek için müşteri sayısı, en düşük ve en yüksek gelir.
WITH ranked AS(
    SELECT
       NTILE(4) OVER (ORDER BY monthly_income) AS income_quartile,
       city,
       monthly_income
    FROM customers
)
SELECT
    income_quartile,
    COUNT(*) AS customer_count,
    MIN(monthly_income) AS min_income,
    MAX(monthly_income) AS max_income
FROM ranked
GROUP BY income_quartile
ORDER BY income_quartile;


-- Soru 4: Her müşterinin en yüksek bakiyeli hesabı hangisi?
-- Müşteri no, hesap no, hesap türü, bakiye. Müşteri başına tek satır.
WITH ranked AS(
    SELECT
        customer_id,
        account_id,
        account_type,
        balance,
        ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY balance DESC) AS rn
    FROM accounts
)
SELECT *
FROM ranked
WHERE rn = 1;


-- Soru 5: Her kredi türünde tutarı en büyük 5 kredi hangileri?
-- Eşit tutarlı krediler aynı sırayı alsın (hangi fonksiyon?).
WITH ranked AS(
    SELECT
       DENSE_RANK() OVER (PARTITION BY loan_type ORDER BY loan_amount DESC) AS rn,
       loan_id,
       loan_type,
       loan_amount
    FROM loans
)
SELECT *
FROM ranked
WHERE rn <= 5;


-- Soru 6: Her ay (YYYY-MM) en çok harcama yapan müşteri kim?
-- Sadece başarılı expense işlemleri. Ay, müşteri no, ad soyad, toplam harcama.
-- İpucu: Önce ay + müşteri bazında toplamı bul (CTE 1), sonra ay içinde sırala (CTE 2).
-- CTE 1: her ay, her müşterinin toplam başarılı harcaması
WITH monthly_spending AS (
    SELECT
        DATE_FORMAT(t.transaction_date, '%Y-%m') AS spending_month,
        c.customer_id,
        c.first_name,
        c.last_name,
        SUM(t.amount) AS total_spent
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
    INNER JOIN customers c
        ON a.customer_id = c.customer_id
    WHERE t.status = 'successful'
      AND t.transaction_type = 'expense'
    GROUP BY spending_month, c.customer_id, c.first_name, c.last_name
),
ranked AS (
    SELECT
        spending_month,
        customer_id,
        first_name,
        last_name,
        total_spent,
        ROW_NUMBER() OVER (
            PARTITION BY spending_month
            ORDER BY total_spent DESC
        ) AS rn
    FROM monthly_spending
)
SELECT
    spending_month,
    customer_id,
    CONCAT(first_name, ' ', last_name) AS customer_name,
    total_spent
FROM ranked
WHERE rn = 1
ORDER BY spending_month;


