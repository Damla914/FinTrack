-- =============================================================
-- 11 · Window fonksiyonları
-- Bölüm A · Sıralama:            ROW_NUMBER, RANK, DENSE_RANK, NTILE
-- Bölüm B · Kümülatif/hareketli: SUM/AVG OVER, ROWS BETWEEN, SUM() OVER ()
-- Bölüm C · Önceki/sonraki satır: LAG, LEAD
-- Not: Window fonksiyonu satırları GROUP BY gibi birleştirmez; her satır kalır,
--      yanına hesaplanan değer eklenir.
-- =============================================================
USE fintrack;

-- =============================================================
-- BÖLÜM A · SIRALAMA
-- =============================================================

-- Soru 1: Her şehirde müşterileri gelire göre (büyükten küçüğe) sırala.
-- ROW_NUMBER, RANK ve DENSE_RANK sonuçlarını yan yana üç sütun olarak göster.
SELECT
   ROW_NUMBER() OVER (PARTITION BY city ORDER BY monthly_income DESC) AS row_num,
   RANK() OVER (PARTITION BY city ORDER BY monthly_income DESC) AS rank_num,
   DENSE_RANK() OVER (PARTITION BY city ORDER BY monthly_income DESC) AS dense_rank_num,
   customer_id, 
   first_name,
   last_name,
   city,
   monthly_income 
FROM customers;
-- Fark (eşit değerlerde ortaya çıkar):
-- ROW_NUMBER: Eşitlik olsa bile her satıra farklı numara verir (1, 2, 3, 4).
-- RANK      : Eşitlere aynı sırayı verir, sonra numara atlar (1, 2, 2, 4).
-- DENSE_RANK: Eşitlere aynı sırayı verir, numara atlamaz (1, 2, 2, 3).
-- Bu veride gelirler kuruşlu olduğu için eşitlik yok; üç sütun aynı görünür.
-- Farkı görmek için ORDER BY ROUND(monthly_income, -4) ile dene.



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




-- =============================================================
-- BÖLÜM B · KÜMÜLATİF TOPLAM, HAREKETLİ ORTALAMA, PAY
-- Kalıp: SUM(x) OVER (PARTITION BY ... ORDER BY ...)
--   ORDER BY yazılınca toplam "baştan bu satıra kadar" birikerek hesaplanır.
--   ROWS BETWEEN 2 PRECEDING AND CURRENT ROW → bu satır + önceki 2 satır.
--   SUM(x) OVER () → PARTITION/ORDER yok: bütün tablonun toplamı her satıra yazılır.
-- =============================================================

-- Soru 7: 1 numaralı hesabın başarılı işlemlerini tarih sırasıyla listele.
-- Her işlemin yanına o ana kadarki kümülatif tutarı yaz.
-- Sonra aynı sorguyu tüm hesaplar için çalıştır (WHERE'i kaldır, PARTITION BY ekle).
-- İpucu: SUM(amount) OVER (PARTITION BY account_id ORDER BY transaction_date)
-- 7a: Sadece 1 numaralı hesap
SELECT
    transaction_id,
    transaction_date,
    amount,
    SUM(amount) OVER (ORDER BY transaction_date) AS running_total
FROM transactions
WHERE account_id = 1
  AND status = 'successful'
ORDER BY transaction_date;

-- 7b: Tüm hesaplar (kümülatif toplam her hesapta sıfırdan başlar)
SELECT
    account_id,
    transaction_id,
    transaction_date,
    amount,
    SUM(amount) OVER (
        PARTITION BY account_id
        ORDER BY transaction_date
    ) AS running_total
FROM transactions
WHERE status = 'successful'
ORDER BY account_id, transaction_date;



-- Soru 8: Her ayın başarılı işlem hacmi ve yılbaşından o aya kadarki kümülatif toplam.
-- Kümülatif toplam her yılın Ocak ayında sıfırdan başlamalı.
-- İpucu: Önce aylık toplamı CTE'de bul. Sonra SUM(...) OVER (PARTITION BY yıl ORDER BY ay).
WITH monthly_volume AS (
    SELECT
        YEAR(transaction_date) AS txn_year,
        DATE_FORMAT(transaction_date, '%Y-%m') AS txn_month,
        SUM(amount) AS total_amount
    FROM transactions
    WHERE status = 'successful'
    GROUP BY txn_year, txn_month
)
SELECT
    txn_month,
    total_amount,
    SUM(total_amount) OVER (
        PARTITION BY txn_year
        ORDER BY txn_month
    ) AS ytd_total
FROM monthly_volume
ORDER BY txn_month;



-- Soru 9: Aylık başarılı işlem hacmi ve 3 aylık hareketli ortalama.
-- (Bu ay + önceki 2 ayın ortalaması; dalgalanmayı yumuşatır, trendi gösterir.)
-- İpucu: AVG(...) OVER (ORDER BY ay ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
-- Not: İlk iki ayda önceki 2 ay olmadığı için ortalama 1 ya da 2 aydan hesaplanır.
WITH monthly_volume AS (
    SELECT
        DATE_FORMAT(transaction_date, '%Y-%m') AS txn_month,
        SUM(amount) AS total_amount
    FROM transactions
    WHERE status = 'successful'
    GROUP BY txn_month
)
SELECT
    txn_month,
    total_amount,
    ROUND(AVG(total_amount) OVER (
        ORDER BY txn_month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2) AS moving_avg_3m
FROM monthly_volume
ORDER BY txn_month;



-- Soru 10: Harcama kategorilerine göre toplam başarılı harcama ve
-- her kategorinin tüm harcamalar içindeki payı (%).
-- Kontrol: Pay sütununun toplamı 100 olmalı.
-- İpucu: GROUP BY ile kategori toplamı, sonra SUM(SUM(amount)) OVER () ile genel toplam.
SELECT
    merchant_category,
    SUM(amount) AS category_total,
    ROUND(100 * SUM(amount) / SUM(SUM(amount)) OVER (), 2) AS share_percent
FROM transactions
WHERE status = 'successful'
  AND transaction_type = 'expense'
GROUP BY merchant_category
ORDER BY category_total DESC;



-- Soru 11: Her müşterinin geliri, yaşadığı şehrin ortalama geliri ve aradaki fark.
-- Şehrinin ortalamasından en çok yüksek gelire sahip 10 müşteri kim?
-- İpucu: AVG(monthly_income) OVER (PARTITION BY city) — GROUP BY yok!
WITH income_vs_city AS (
    SELECT
        customer_id,
        CONCAT(first_name, ' ', last_name) AS customer_name,
        city,
        monthly_income,
        ROUND(AVG(monthly_income) OVER (PARTITION BY city), 2) AS city_avg_income
    FROM customers
)
SELECT
    customer_id,
    customer_name,
    city,
    monthly_income,
    city_avg_income,
    monthly_income - city_avg_income AS diff_from_city_avg
FROM income_vs_city
ORDER BY diff_from_city_avg DESC
LIMIT 10;



-- =============================================================
-- BÖLÜM C · LAG / LEAD
-- LAG(x)  → aynı penceredeki bir ÖNCEKİ satırın x değeri (ilk satırda NULL)
-- LEAD(x) → bir SONRAKİ satırın x değeri (son satırda NULL)
-- Hangi satırın "önceki" olduğunu OVER (... ORDER BY ...) belirler.
-- =============================================================

-- Soru 12: Aylık başarılı işlem hacmi, bir önceki ayın hacmi ve aydan aya büyüme (%).
-- Büyüme % = (bu ay - geçen ay) / geçen ay * 100
-- İpucu: LAG(total_amount) OVER (ORDER BY ay). Sıfıra bölmeye karşı NULLIF kullan.
WITH monthly_volume AS (
    SELECT
        DATE_FORMAT(transaction_date, '%Y-%m') AS txn_month,
        SUM(amount) AS total_amount
    FROM transactions
    WHERE status = 'successful'
    GROUP BY txn_month
),
with_previous AS (
    SELECT
        txn_month,
        total_amount,
        LAG(total_amount) OVER (ORDER BY txn_month) AS prev_month_amount
    FROM monthly_volume
)
SELECT
    txn_month,
    total_amount,
    prev_month_amount,
    ROUND(100 * (total_amount - prev_month_amount)
          / NULLIF(prev_month_amount, 0), 2) AS mom_growth_percent
FROM with_previous
ORDER BY txn_month;



-- Soru 13: Müşterilerin ardışık iki işlemi arasında kaç gün geçiyor?
-- a) Her işlemin yanına aynı müşterinin bir önceki işlem tarihini ve gün farkını yaz.
-- b) Müşteri başına ortalama gün farkını bul; en sık işlem yapan 10 müşteri kim?
-- İpucu: Müşteriye ulaşmak için accounts JOIN. LAG(...) OVER (PARTITION BY customer_id ORDER BY ...)
-- 13a: Her işlemin yanında aynı müşterinin önceki işlemi ve gün farkı
SELECT
    a.customer_id,
    t.transaction_id,
    t.transaction_date,
    LAG(t.transaction_date) OVER (
        PARTITION BY a.customer_id
        ORDER BY t.transaction_date
    ) AS prev_transaction_date,
    DATEDIFF(
        t.transaction_date,
        LAG(t.transaction_date) OVER (PARTITION BY a.customer_id ORDER BY t.transaction_date)
    ) AS days_since_prev
FROM transactions t
INNER JOIN accounts a
    ON t.account_id = a.account_id
ORDER BY a.customer_id, t.transaction_date;

-- 13b: Müşteri başına ortalama gün farkı; en sık işlem yapan 10 müşteri
-- (Her müşterinin ilk işleminde gün farkı NULL'dur; AVG NULL'ları hesaba katmaz.)
WITH gaps AS (
    SELECT
        a.customer_id,
        DATEDIFF(
            t.transaction_date,
            LAG(t.transaction_date) OVER (PARTITION BY a.customer_id ORDER BY t.transaction_date)
        ) AS days_since_prev
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
)
SELECT
    g.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    COUNT(*) AS transaction_count,
    ROUND(AVG(g.days_since_prev), 1) AS avg_days_between
FROM gaps g
INNER JOIN customers c
    ON g.customer_id = c.customer_id
GROUP BY g.customer_id, customer_name
HAVING COUNT(*) >= 5
ORDER BY avg_days_between
LIMIT 10;



-- Soru 14: Kredi ödemeleri arasındaki boşluklar.
-- Her ödemenin yanına aynı kredinin bir önceki ödeme tarihini ve gün farkını yaz.
-- İki ödeme arasında 60 günden fazla geçen durumları listele.
-- Bu boşluklar en çok hangi kredi durumunda (active / closed / defaulted) görülüyor?
-- 14a: Her ödemenin yanında önceki ödeme ve gün farkı
WITH payment_gaps AS (
    SELECT
        p.loan_id,
        l.status AS loan_status,
        p.payment_id,
        p.payment_date,
        LAG(p.payment_date) OVER (
            PARTITION BY p.loan_id
            ORDER BY p.payment_date
        ) AS prev_payment_date
    FROM payments p
    INNER JOIN loans l
        ON p.loan_id = l.loan_id
)
SELECT
    loan_id,
    loan_status,
    payment_id,
    prev_payment_date,
    payment_date,
    DATEDIFF(payment_date, prev_payment_date) AS days_gap
FROM payment_gaps
WHERE DATEDIFF(payment_date, prev_payment_date) > 60
ORDER BY days_gap DESC;

-- 14b: 60 günden uzun boşlukların kredi durumuna göre dağılımı
WITH payment_gaps AS (
    SELECT
        l.status AS loan_status,
        DATEDIFF(
            p.payment_date,
            LAG(p.payment_date) OVER (PARTITION BY p.loan_id ORDER BY p.payment_date)
        ) AS days_gap
    FROM payments p
    INNER JOIN loans l
        ON p.loan_id = l.loan_id
)
SELECT
    loan_status,
    COUNT(*) AS gaps_over_60_days
FROM payment_gaps
WHERE days_gap > 60
GROUP BY loan_status
ORDER BY gaps_over_60_days DESC;



-- Bonus 15: Her kredinin her ödemesinin yanına bir SONRAKİ ödemenin tarihini yaz.
-- Sonraki ödemesi olmayan satır, o kredinin son ödemesidir.
-- Her kredinin son ödeme tarihini bu yöntemle bul.
-- İpucu: LEAD(...) ... WHERE next_payment_date IS NULL
WITH next_payments AS (
    SELECT
        loan_id,
        payment_id,
        payment_date,
        LEAD(payment_date) OVER (
            PARTITION BY loan_id
            ORDER BY payment_date, payment_id
        ) AS next_payment_date
    FROM payments
)
SELECT
    loan_id,
    payment_date AS last_payment_date
FROM next_payments
WHERE next_payment_date IS NULL
ORDER BY loan_id;
-- Kontrol: Aynı sonuç SELECT loan_id, MAX(payment_date) FROM payments GROUP BY loan_id ile de bulunur.

