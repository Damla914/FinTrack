-- =============================================================
-- 12 · Veri kalitesi, temizleme ve performans
-- Bölüm A · Bütünlük kontrolleri (07'den taşındı, çözülmüş)
-- Bölüm B · NULL, tekrar ve iş kuralı kontrolleri
-- Bölüm C · Metin ve tip fonksiyonları: CONCAT, UPPER, TRIM, LEFT, LENGTH,
--           COALESCE, NULLIF, CAST, ROUND
-- Bölüm D · Performans: EXPLAIN ve index
-- Amaç: Analize başlamadan önce verinin güvenilir olduğunu kanıtlamak.
-- =============================================================
USE fintrack;

-- =============================================================
-- BÖLÜM A · BÜTÜNLÜK KONTROLLERİ
-- =============================================================

-- Kontrol: tablo başına kayıt sayısı
SELECT 'customers' AS table_name, COUNT(*) AS total FROM customers
UNION ALL
SELECT 'accounts', COUNT(*) FROM accounts
UNION ALL
SELECT 'transactions', COUNT(*) FROM transactions
UNION ALL
SELECT 'loans', COUNT(*) FROM loans
UNION ALL
SELECT 'payments', COUNT(*) FROM payments;

-- Kontrol: sahipsiz (yetim) kayıtlar. Üç sorgu da 0 dönmeli.
SELECT COUNT(*) AS invalid_accounts
FROM accounts a
LEFT JOIN customers c
    ON a.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

SELECT COUNT(*) AS invalid_transactions
FROM transactions t
LEFT JOIN accounts a
    ON t.account_id = a.account_id
WHERE a.account_id IS NULL;

SELECT COUNT(*) AS invalid_payments
FROM payments p
LEFT JOIN loans l
    ON p.loan_id = l.loan_id
WHERE l.loan_id IS NULL;


-- =============================================================
-- BÖLÜM B · NULL, TEKRAR VE İŞ KURALI KONTROLLERİ
-- =============================================================

-- Soru 1: customers tablosunda birth_date, city ve monthly_income sütunlarında
-- kaç NULL değer var? Tek sorguda, her sütun için ayrı sayı.
-- İpucu: COUNT(*) - COUNT(sütun) = NULL sayısı (COUNT(sütun) NULL'ları saymaz).
SELECT
    COUNT(*) AS total_customers,
    COUNT(*) - COUNT(birth_date)     AS null_birth_date,
    COUNT(*) - COUNT(city)           AS null_city,
    COUNT(*) - COUNT(monthly_income) AS null_monthly_income
FROM customers;



-- Soru 2: İşlem türüne göre merchant_category NULL oranı (%) nedir?
-- Beklenen: expense için %0, income ve transfer için %100.
-- Farklı çıkarsa veri üretiminde hata var demektir.
SELECT
    transaction_type,
    COUNT(*) AS total_transactions,
    COUNT(*) - COUNT(merchant_category) AS null_category,
    ROUND(100 * (COUNT(*) - COUNT(merchant_category)) / COUNT(*), 2) AS null_category_percent
FROM transactions
GROUP BY transaction_type;



-- Soru 3: Aynı ad, soyad ve doğum tarihine sahip birden fazla müşteri var mı?
-- (Gerçek hayatta mükerrer kayıt şüphesi.)
-- İpucu: GROUP BY ... HAVING COUNT(*) > 1
SELECT
    first_name,
    last_name,
    birth_date,
    COUNT(*) AS duplicate_count
FROM customers
GROUP BY first_name, last_name, birth_date
HAVING COUNT(*) > 1;



-- Soru 4: İş kuralı raporu. Aşağıdaki kuralları ihlal eden kayıt sayısını
-- tek bir tabloda göster (kural_adı, ihlal_sayısı). Hepsi 0 olmalı.
--   a) Hesap, müşterinin kayıt tarihinden önce açılmış
--   b) Kredi, müşterinin kayıt tarihinden önce başlamış
--   c) İşlem, hesabın açılış tarihinden önce yapılmış
--   d) Vadesi geçmiş ama durumu 'active' olan kredi
--   e) Ödenen toplam (completed + pending) kredi tutarını aşan kredi
-- İpucu: Her kural ayrı bir SELECT 'kural adı', COUNT(*) ...; hepsini UNION ALL ile birleştir.
--        (e) için önce kredi başına ödeme toplamını CTE ya da alt sorguda bul.
SELECT 'a) Hesap kayıttan önce açılmış' AS rule_name, COUNT(*) AS violations
FROM accounts a
INNER JOIN customers c ON a.customer_id = c.customer_id
WHERE a.open_date < c.registration_date

UNION ALL

SELECT 'b) Kredi kayıttan önce başlamış', COUNT(*)
FROM loans l
INNER JOIN customers c ON l.customer_id = c.customer_id
WHERE l.start_date < c.registration_date

UNION ALL

SELECT 'c) İşlem hesap açılışından önce', COUNT(*)
FROM transactions t
INNER JOIN accounts a ON t.account_id = a.account_id
WHERE DATE(t.transaction_date) < a.open_date

UNION ALL

SELECT 'd) Vadesi geçmiş ama active kredi', COUNT(*)
FROM loans
WHERE status = 'active'
  AND due_date < CURDATE()

UNION ALL

SELECT 'e) Ödeme toplamı kredi tutarını aşıyor', COUNT(*)
FROM loans l
INNER JOIN (
    SELECT loan_id, SUM(amount) AS total_paid
    FROM payments
    WHERE payment_status IN ('completed', 'pending')
    GROUP BY loan_id
) p ON l.loan_id = p.loan_id
WHERE p.total_paid > l.loan_amount;
-- Bulgu (19.12.2026): (d) kuralında 2 ihlal çıktı. Veri 13.12.2026'da üretildi; o gün
-- vadesi gelmemiş 2 kredinin vadesi aradaki günlerde doldu ama durumu 'active' kaldı.
-- Ders: Durum (status) sütunları zamanla eskir. Gerçek sistemlerde bunu her gece
-- çalışan bir güncelleme işi düzeltir; analizde ise durumu tarihten hesaplamak daha güvenlidir.



-- Soru 5: Aykırı değerler. Her işlem türü için ortalamadan 3 standart sapmadan
-- fazla uzaklaşan işlemler var mı? Tür başına kaç tane?
-- İpucu: AVG(amount) OVER (PARTITION BY transaction_type),
--        STDDEV(amount) OVER (PARTITION BY transaction_type) → CTE → WHERE ABS(...) > 3 * std
WITH stats AS (
    SELECT
        transaction_id,
        transaction_type,
        amount,
        AVG(amount)    OVER (PARTITION BY transaction_type) AS avg_amount,
        STDDEV(amount) OVER (PARTITION BY transaction_type) AS std_amount
    FROM transactions
)
SELECT
    transaction_type,
    COUNT(*) AS outlier_count
FROM stats
WHERE ABS(amount - avg_amount) > 3 * std_amount
GROUP BY transaction_type;
-- Not: Tutarlar düzgün (uniform) dağılımla üretildiği için 3 standart sapma dışında
-- değer çıkmaz (sonuç boş). Gerçek veride bu sorgu hatalı/şüpheli işlemleri yakalar.



-- =============================================================
-- BÖLÜM C · METİN VE TİP FONKSİYONLARI
-- =============================================================

-- Soru 6: Müşteri listesini rapora hazır hale getir:
--   - Ad soyad tek sütunda ("Ayşe Yılmaz")
--   - Şehir büyük harfle ("İSTANBUL")
--   - Baş harfler ("A.Y.")
--   - Gelir bin TL olarak, tam sayı ("45 bin" gibi değil, 45 → sayı)
-- İpucu: CONCAT, UPPER, LEFT, ROUND(monthly_income / 1000)
SELECT
    customer_id,
    CONCAT(first_name, ' ', last_name) AS full_name,
    UPPER(city) AS city_upper,
    CONCAT(LEFT(first_name, 1), '.', LEFT(last_name, 1), '.') AS initials,
    ROUND(monthly_income / 1000) AS income_thousand_try
FROM customers;
-- Not: UPPER('istanbul') tablo turkish collation kullandığı için 'İSTANBUL' döner.



-- Soru 7: Şehir veya isim alanlarında başta/sonda gereksiz boşluk var mı?
-- İpucu: LENGTH(city) <> LENGTH(TRIM(city))
-- Not: Gerçek veride bu çok sık görülür; boşluklu 'İstanbul ' ile 'İstanbul'
--      GROUP BY'da iki ayrı şehir gibi görünür.
SELECT
    SUM(LENGTH(city)       <> LENGTH(TRIM(city)))       AS city_with_spaces,
    SUM(LENGTH(first_name) <> LENGTH(TRIM(first_name))) AS first_name_with_spaces,
    SUM(LENGTH(last_name)  <> LENGTH(TRIM(last_name)))  AS last_name_with_spaces
FROM customers;
-- MySQL'de karşılaştırma 1 (doğru) ya da 0 (yanlış) döner; SUM ile doğru olanlar sayılır.
-- Temizlemek gerekseydi: UPDATE customers SET city = TRIM(city);



-- Soru 8: Harcama raporu: merchant_category NULL olan satırlarda
-- 'not_applicable' yazsın; tutar tam sayıya çevrilmiş olsun.
-- İpucu: COALESCE(merchant_category, 'not_applicable'), CAST(amount AS SIGNED)
-- Soru: CAST(amount AS SIGNED) ile ROUND(amount) aynı sonucu veriyor mu? Dene ve yorum yaz.
SELECT
    transaction_id,
    transaction_type,
    COALESCE(merchant_category, 'not_applicable') AS merchant_category,
    amount,
    CAST(amount AS SIGNED) AS amount_cast,
    ROUND(amount) AS amount_round
FROM transactions
LIMIT 20;
-- Yorum: DECIMAL değerde ikisi de en yakın tam sayıya yuvarlar (12.70 → 13), sonuç aynıdır.
-- Fark: ROUND hâlâ DECIMAL döner ve ROUND(x, 2) gibi basamak alır; CAST tipi tam sayıya çevirir.
-- Aşağı yuvarlamak (kesmek) gerekirse FLOOR(amount) kullanılır.



-- Soru 9: Kanal bazında başarısızlık oranı (%) nedir?
-- Sıfıra bölmeye karşı NULLIF kullan.
SELECT
    channel,
    COUNT(*) AS total_transactions,
    SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END) AS failed_transactions,
    ROUND(
        100 * SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0),
        2
    ) AS failure_rate_percent
FROM transactions
GROUP BY channel
ORDER BY failure_rate_percent DESC;



-- =============================================================
-- BÖLÜM D · PERFORMANS: EXPLAIN VE INDEX
-- EXPLAIN, MySQL'in sorguyu nasıl çalıştıracağını gösterir (sorguyu çalıştırmaz).
-- Bakılacak sütunlar: type (ALL = tüm tabloyu tarıyor, range/ref = index kullanıyor),
--                     key (kullanılan index), rows (taranacak tahmini satır sayısı)
-- =============================================================

-- Soru 10: Aşağıdaki adımları sırayla çalıştır ve her EXPLAIN sonucunda
-- type, key ve rows değerlerini yorum satırı olarak not al.
--   1) EXPLAIN SELECT * FROM transactions WHERE transaction_date >= '2026-12-01';
--   2) DROP INDEX idx_transactions_date ON transactions;
--   3) Aynı EXPLAIN'i tekrar çalıştır. Ne değişti?
--   4) CREATE INDEX idx_transactions_date ON transactions (transaction_date);
--      (Index'i geri eklemeyi unutma!)
-- Soru: Index varken rows değeri neden daha düşük?
-- Bonus: Index varken tarihi '2026-01-01' yapıp EXPLAIN'i tekrar çalıştır.
--        Index olduğu halde type = ALL çıkıyor. Neden? (İpucu: satırların ne kadarı
--        bu koşulu sağlıyor? Çok satır dönecekse MySQL tüm tabloyu okumayı daha hızlı bulur.)
-- 1) Index varken
EXPLAIN SELECT * FROM transactions WHERE transaction_date >= '2026-12-01';
-- Sonuç: type = range, key = idx_transactions_date, rows ≈ 2.500

-- 2) Index'i kaldır
DROP INDEX idx_transactions_date ON transactions;

-- 3) Index yokken
EXPLAIN SELECT * FROM transactions WHERE transaction_date >= '2026-12-01';
-- Sonuç: type = ALL, key = NULL, rows ≈ 20.000 (tüm tablo taranıyor)

-- 4) Index'i geri ekle
CREATE INDEX idx_transactions_date ON transactions (transaction_date);

-- Cevap: Index, tarihleri sıralı tutan bir "içindekiler" gibidir. MySQL doğrudan
-- 2026-12-01'e atlayıp sadece o tarihten sonraki satırları okur; index yokken
-- 20.000 satırın hepsine tek tek bakmak zorundadır.

-- Bonus:
EXPLAIN SELECT * FROM transactions WHERE transaction_date >= '2026-01-01';
-- Sonuç: type = ALL. Satırların yaklaşık yarısı koşulu sağlıyor; bu kadar çok satır
-- için index'ten tek tek atlamak, tabloyu baştan sona okumaktan daha yavaş olduğundan
-- MySQL index'i kullanmamayı seçiyor.


