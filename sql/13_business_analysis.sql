-- =============================================================
-- 13 · İş analizleri
-- Bölüm A · RFM müşteri segmentasyonu
-- Bölüm B · Kohort / elde tutma analizi
-- Bölüm C · Kredi risk analizi
-- Bölüm D · Kanal ve kategori davranışı
-- Not: Veri sentetiktir. Bulgular gerçek müşteri davranışını değil,
--      veri üretim kurallarını yansıtır.
-- =============================================================
USE fintrack;

-- =============================================================
-- BÖLÜM A · RFM SEGMENTASYONU
-- R (Recency)   : Son harcamadan bu yana geçen gün (az = iyi)
-- F (Frequency) : Harcama sayısı (çok = iyi)
-- M (Monetary)  : Toplam harcama (çok = iyi)
-- Sadece başarılı expense işlemleri kullanılır; hiç harcaması olmayan
-- müşteriler RFM kapsamı dışındadır.
-- =============================================================

-- Soru 1: Her müşterinin recency, frequency ve monetary değerleri nedir?
SELECT
    a.customer_id,
    DATEDIFF(CURDATE(), MAX(t.transaction_date)) AS recency_days,
    COUNT(*) AS frequency,
    SUM(t.amount) AS monetary
FROM transactions t
INNER JOIN accounts a
    ON t.account_id = a.account_id
WHERE t.status = 'successful'
  AND t.transaction_type = 'expense'
GROUP BY a.customer_id
ORDER BY monetary DESC;

-- Soru 2: Her müşterinin R, F ve M skoru (1–5, 5 = en iyi) nedir?
-- Recency'de az gün iyi olduğu için sıralama DESC: en eski müşteri 1, en yeni 5 alır.
-- customer_id, eşit değerlerde sonucun her çalıştırmada aynı kalmasını sağlar.
WITH rfm AS (
    SELECT
        a.customer_id,
        DATEDIFF(CURDATE(), MAX(t.transaction_date)) AS recency_days,
        COUNT(*) AS frequency,
        SUM(t.amount) AS monetary
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
    WHERE t.status = 'successful'
      AND t.transaction_type = 'expense'
    GROUP BY a.customer_id
)
SELECT
    customer_id,
    recency_days,
    frequency,
    monetary,
    NTILE(5) OVER (ORDER BY recency_days DESC, customer_id) AS r_score,
    NTILE(5) OVER (ORDER BY frequency, customer_id) AS f_score,
    NTILE(5) OVER (ORDER BY monetary, customer_id) AS m_score
FROM rfm
ORDER BY customer_id;

-- Soru 3: Her segmentte kaç müşteri var, ortalama harcamaları nedir?
--   Champions : R >= 4 ve F >= 4
--   At Risk   : R <= 2 ve F >= 3  (eskiden sık geliyordu, artık gelmiyor)
--   Loyal     : F >= 4            (yukarıdakilere girmeyenler)
--   Lost      : R <= 2 ve F <= 2
--   Others    : geri kalan herkes
-- CASE'de ilk tutan koşul kazanır. At Risk, Loyal'dan önce gelmeli; yoksa
-- uzun süredir gelmeyen F >= 4 müşteriler Loyal sayılır ve risk gizlenir.
WITH rfm AS (
    SELECT
        a.customer_id,
        DATEDIFF(CURDATE(), MAX(t.transaction_date)) AS recency_days,
        COUNT(*) AS frequency,
        SUM(t.amount) AS monetary
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
    WHERE t.status = 'successful'
      AND t.transaction_type = 'expense'
    GROUP BY a.customer_id
),
scores AS (
    SELECT
        customer_id,
        recency_days,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC, customer_id) AS r_score,
        NTILE(5) OVER (ORDER BY frequency, customer_id) AS f_score
    FROM rfm
),
segments AS (
    SELECT
        customer_id,
        recency_days,
        monetary,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 THEN 'Champions'
            WHEN r_score <= 2 AND f_score >= 3 THEN 'At Risk'
            WHEN f_score >= 4 THEN 'Loyal'
            WHEN r_score <= 2 THEN 'Lost'
            ELSE 'Others'
        END AS segment
    FROM scores
)
SELECT
    segment,
    COUNT(*) AS customer_count,
    ROUND(AVG(recency_days), 1) AS avg_recency_days,
    ROUND(AVG(monetary), 2) AS avg_spending,
    ROUND(100 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 2) AS spending_share_percent
FROM segments
GROUP BY segment
ORDER BY avg_spending DESC;

-- Yorum (25.12.2026):
-- Champions, harcaması olan 782 müşterinin %21'i (165 kişi) ama harcamanın %34'ünü yapıyor.
-- At Risk grubundaki 142 müşteri harcamanın %22'sini oluşturuyor ve ortalama 78 gündür
-- harcama yapmamış. Geri kazanma kampanyasında öncelik bu grupta olmalı.


-- =============================================================
-- BÖLÜM B · KOHORT ANALİZİ
-- Kohort: ilk başarılı işlemini aynı ay içinde yapan müşteri grubu.
-- =============================================================

-- Soru 4: Her kohortta kaç müşteri var?
WITH first_transactions AS (
    SELECT
        a.customer_id,
        DATE_FORMAT(MIN(t.transaction_date), '%Y-%m') AS cohort_month
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
    WHERE t.status = 'successful'
    GROUP BY a.customer_id
)
SELECT
    cohort_month,
    COUNT(*) AS cohort_size
FROM first_transactions
GROUP BY cohort_month
ORDER BY cohort_month;

-- Soru 5: Her kohortta, ilk aydan sonraki her ayda kaç farklı müşteri aktif?
-- month_index = 0 kohort ayının kendisidir; o satır kohort büyüklüğüne eşittir.
WITH customer_months AS (
    SELECT DISTINCT
        a.customer_id,
        CAST(DATE_FORMAT(t.transaction_date, '%Y-%m-01') AS DATE) AS activity_month
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
    WHERE t.status = 'successful'
),
with_cohort AS (
    SELECT
        customer_id,
        activity_month,
        MIN(activity_month) OVER (PARTITION BY customer_id) AS cohort_month
    FROM customer_months
)
SELECT
    DATE_FORMAT(cohort_month, '%Y-%m') AS cohort,
    TIMESTAMPDIFF(MONTH, cohort_month, activity_month) AS month_index,
    COUNT(DISTINCT customer_id) AS active_customers
FROM with_cohort
GROUP BY cohort_month, month_index
ORDER BY cohort_month, month_index;

-- Soru 6: 2025 ve sonrası kohortların 1., 3. ve 6. ay elde tutma oranı (%) nedir?
-- Henüz tamamlanmamış aylar 0 değil NULL görünür: "kimse gelmedi" ile
-- "o ay daha bitmedi" farklı şeylerdir. Verinin son ayı yarım olduğu için
-- ölçülen ay, verideki son aydan önce olmalıdır.
WITH customer_months AS (
    SELECT DISTINCT
        a.customer_id,
        CAST(DATE_FORMAT(t.transaction_date, '%Y-%m-01') AS DATE) AS activity_month
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
    WHERE t.status = 'successful'
),
with_cohort AS (
    SELECT
        customer_id,
        activity_month,
        MIN(activity_month) OVER (PARTITION BY customer_id) AS cohort_month,
        MAX(activity_month) OVER () AS last_data_month
    FROM customer_months
),
cohort_counts AS (
    SELECT
        cohort_month,
        TIMESTAMPDIFF(MONTH, cohort_month, MAX(last_data_month)) AS months_available,
        COUNT(DISTINCT customer_id) AS cohort_size,
        SUM(CASE WHEN TIMESTAMPDIFF(MONTH, cohort_month, activity_month) = 1 THEN 1 ELSE 0 END) AS active_m1,
        SUM(CASE WHEN TIMESTAMPDIFF(MONTH, cohort_month, activity_month) = 3 THEN 1 ELSE 0 END) AS active_m3,
        SUM(CASE WHEN TIMESTAMPDIFF(MONTH, cohort_month, activity_month) = 6 THEN 1 ELSE 0 END) AS active_m6
    FROM with_cohort
    WHERE cohort_month >= '2025-01-01'
    GROUP BY cohort_month
)
SELECT
    DATE_FORMAT(cohort_month, '%Y-%m') AS cohort,
    cohort_size,
    CASE WHEN months_available > 1 THEN ROUND(100 * active_m1 / cohort_size, 1) END AS month_1_percent,
    CASE WHEN months_available > 3 THEN ROUND(100 * active_m3 / cohort_size, 1) END AS month_3_percent,
    CASE WHEN months_available > 6 THEN ROUND(100 * active_m6 / cohort_size, 1) END AS month_6_percent
FROM cohort_counts
ORDER BY cohort_month;

-- Yorum (25.12.2026):
-- 1. ay oranı 2025 başındaki kohortlarda %40-50, 2026 ortasından sonra %94-100.
-- Bu gerçek bir iyileşme DEĞİL, veri üretiminin yan etkisidir: her hesaba yaşından
-- bağımsız olarak benzer sayıda işlem düşüyor, yeni hesaplarda işlemler birkaç aya sıkışıyor.
-- Kohortlar da küçük (14-46 kişi); tek müşteri oranı 2-7 puan değiştirebilir.


-- =============================================================
-- BÖLÜM C · KREDİ RİSK ANALİZİ
-- Default (temerrüt) oranı = defaulted kredi sayısı / toplam kredi sayısı
-- =============================================================

-- Soru 7: Kredi türüne göre default oranı (%) nedir?
SELECT
    loan_type,
    COUNT(*) AS loan_count,
    SUM(CASE WHEN status = 'defaulted' THEN 1 ELSE 0 END) AS defaulted_count,
    ROUND(100 * SUM(CASE WHEN status = 'defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_percent
FROM loans
GROUP BY loan_type
ORDER BY default_rate_percent DESC;

-- Soru 8: Müşterinin gelir grubuna göre default oranı (%) nedir?
SELECT
    CASE
        WHEN c.monthly_income < 40000 THEN 'Low'
        WHEN c.monthly_income < 80000 THEN 'Medium'
        ELSE 'High'
    END AS income_group,
    COUNT(*) AS loan_count,
    SUM(CASE WHEN l.status = 'defaulted' THEN 1 ELSE 0 END) AS defaulted_count,
    ROUND(100 * SUM(CASE WHEN l.status = 'defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_percent
FROM loans l
INNER JOIN customers c
    ON l.customer_id = c.customer_id
GROUP BY income_group
ORDER BY MIN(c.monthly_income);

-- Soru 9: Borç yükü (kredi tutarı / yıllık gelir) arttıkça default oranı artıyor mu?
WITH loan_burden AS (
    SELECT
        l.loan_id,
        l.status,
        l.loan_amount / NULLIF(c.monthly_income * 12, 0) AS loan_to_income
    FROM loans l
    INNER JOIN customers c
        ON l.customer_id = c.customer_id
)
SELECT
    CASE
        WHEN loan_to_income < 1 THEN '< 1'
        WHEN loan_to_income < 3 THEN '1-3'
        WHEN loan_to_income < 5 THEN '3-5'
        ELSE '5+'
    END AS burden_band,
    COUNT(*) AS loan_count,
    SUM(CASE WHEN status = 'defaulted' THEN 1 ELSE 0 END) AS defaulted_count,
    ROUND(100 * SUM(CASE WHEN status = 'defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_percent
FROM loan_burden
WHERE loan_to_income IS NOT NULL
GROUP BY burden_band
ORDER BY MIN(loan_to_income);

-- Soru 10: Ödeme oranı en düşük 10 aktif kredi hangileri?
-- elapsed_percent: vadenin ne kadarı geçti? Yeni açılmış bir kredide düşük ödeme
-- oranı normaldir; asıl risk, vadesi ilerlemiş ama ödemesi düşük kredilerdir.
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
    l.loan_type,
    l.loan_amount,
    COALESCE(lp.total_paid, 0) AS total_paid,
    l.loan_amount - COALESCE(lp.total_paid, 0) AS remaining_amount,
    ROUND(100 * COALESCE(lp.total_paid, 0) / l.loan_amount, 2) AS paid_percent,
    ROUND(100 * DATEDIFF(CURDATE(), l.start_date) / DATEDIFF(l.due_date, l.start_date), 2) AS elapsed_percent
FROM loans l
LEFT JOIN loan_payments lp
    ON l.loan_id = lp.loan_id
WHERE l.status = 'active'
ORDER BY paid_percent, l.loan_id
LIMIT 10;

-- Soru 11: Başarısız ödeme oranı en yüksek 10 müşteri kim?
-- En az 5 ödemesi olanlar alınır; 1 ödemesi olup o da başarısız olan müşteri
-- %100 görünür ve listeyi yanıltır.
SELECT
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    COUNT(*) AS payment_count,
    SUM(CASE WHEN p.payment_status = 'failed' THEN 1 ELSE 0 END) AS failed_count,
    ROUND(100 * SUM(CASE WHEN p.payment_status = 'failed' THEN 1 ELSE 0 END) / COUNT(*), 2) AS failed_percent,
    COUNT(DISTINCT CASE WHEN l.status = 'defaulted' THEN l.loan_id END) AS defaulted_loans
FROM payments p
INNER JOIN loans l
    ON p.loan_id = l.loan_id
INNER JOIN customers c
    ON l.customer_id = c.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
HAVING COUNT(*) >= 5
ORDER BY failed_percent DESC, payment_count DESC, c.customer_id
LIMIT 10;

-- Yorum (25.12.2026):
-- Default oranı kredi türüne göre %5,7 ile %13,0 arasında, ama gruplar küçük
-- (örneğin education'da 54 kredinin 7'si). Borç yükü arttıkça risk düzenli artmıyor:
-- 5+ bandındaki %16,7 sadece 18 kredinin 3'ü. Bu farklardan kesin sonuç çıkarılamaz;
-- generator da default'u kredi türü ve gelirden bağımsız belirliyor.
-- Yakından izlenecek krediler: 428, 51 ve 381. Vadelerinin %45-51'i geçmiş, %8'den azı ödenmiş.
-- Başarısız ödeme oranı en yüksek 10 müşterinin hepsinin default olmuş kredisi var.


-- =============================================================
-- BÖLÜM D · KANAL VE KATEGORİ DAVRANIŞI
-- =============================================================

-- Soru 12: Saat dilimine göre hangi kanal kaç kez kullanılıyor? (tüm işlemler)
SELECT
    CASE
        WHEN HOUR(transaction_date) BETWEEN 0 AND 5   THEN 'Gece'
        WHEN HOUR(transaction_date) BETWEEN 6 AND 11  THEN 'Sabah'
        WHEN HOUR(transaction_date) BETWEEN 12 AND 17 THEN 'Öğleden Sonra'
        ELSE 'Akşam'
    END AS time_slot,
    SUM(CASE WHEN channel = 'atm'    THEN 1 ELSE 0 END) AS atm,
    SUM(CASE WHEN channel = 'branch' THEN 1 ELSE 0 END) AS branch,
    SUM(CASE WHEN channel = 'pos'    THEN 1 ELSE 0 END) AS pos,
    SUM(CASE WHEN channel = 'mobile' THEN 1 ELSE 0 END) AS mobile,
    SUM(CASE WHEN channel = 'web'    THEN 1 ELSE 0 END) AS web,
    COUNT(*) AS total_transactions
FROM transactions
GROUP BY time_slot
ORDER BY MIN(HOUR(transaction_date));

-- Soru 13: Her yaş grubunun en çok harcama yaptığı kategori hangisi?
WITH category_spending AS (
    SELECT
        CASE
            WHEN TIMESTAMPDIFF(YEAR, c.birth_date, CURDATE()) <= 25 THEN '18-25'
            WHEN TIMESTAMPDIFF(YEAR, c.birth_date, CURDATE()) <= 35 THEN '26-35'
            WHEN TIMESTAMPDIFF(YEAR, c.birth_date, CURDATE()) <= 50 THEN '36-50'
            ELSE '51+'
        END AS age_group,
        t.merchant_category,
        SUM(t.amount) AS total_spent
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
    INNER JOIN customers c
        ON a.customer_id = c.customer_id
    WHERE t.status = 'successful'
      AND t.transaction_type = 'expense'
    GROUP BY age_group, t.merchant_category
),
ranked AS (
    SELECT
        age_group,
        merchant_category,
        total_spent,
        ROUND(100 * total_spent / SUM(total_spent) OVER (PARTITION BY age_group), 2) AS share_percent,
        RANK() OVER (PARTITION BY age_group ORDER BY total_spent DESC) AS category_rank
    FROM category_spending
)
SELECT
    age_group,
    merchant_category,
    total_spent,
    share_percent
FROM ranked
WHERE category_rank = 1
ORDER BY age_group;

-- Soru 14: Toplam harcamada ilk 10 şehir hangileri, kişi başı harcamaları ne kadar?
-- Kişi başı = şehirdeki tüm kayıtlı müşteriler (hiç harcaması olmayanlar dahil).
WITH customer_spending AS (
    SELECT
        a.customer_id,
        SUM(t.amount) AS total_spent
    FROM transactions t
    INNER JOIN accounts a
        ON t.account_id = a.account_id
    WHERE t.status = 'successful'
      AND t.transaction_type = 'expense'
    GROUP BY a.customer_id
),
city_spending AS (
    SELECT
        c.city,
        COUNT(*) AS customer_count,
        COALESCE(SUM(cs.total_spent), 0) AS total_spent,
        ROUND(COALESCE(SUM(cs.total_spent), 0) / COUNT(*), 2) AS spent_per_customer
    FROM customers c
    LEFT JOIN customer_spending cs
        ON c.customer_id = cs.customer_id
    GROUP BY c.city
)
SELECT
    city,
    customer_count,
    total_spent,
    RANK() OVER (ORDER BY total_spent DESC) AS total_rank,
    spent_per_customer,
    RANK() OVER (ORDER BY spent_per_customer DESC) AS per_customer_rank
FROM city_spending
ORDER BY total_spent DESC
LIMIT 10;

-- Yorum (25.12.2026):
-- Mobile her saat diliminde ilk sırada, pos ikinci. Gece ve gündüz işlem sayısının
-- neredeyse aynı olması, saatlerin rastgele üretilmesinden kaynaklanıyor.
-- Food bütün yaş gruplarında ilk sırada (%29-30).
-- Toplam harcamada 1. olan Gümüşhane kişi başında 49. sırada; toplamı müşteri sayısı
-- büyütüyor. Pazar büyüklüğü için toplam, müşteri değeri için kişi başı harcamaya bakılmalı.
