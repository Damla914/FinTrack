-- =============================================================
-- 05 · Koşullu analiz: CASE ile pivot, oranlar
-- =============================================================
USE fintrack;

-- Soru: İşlem türüne göre başarılı / başarısız / bekleyen işlem sayıları nedir?
SELECT
    transaction_type,
    SUM(CASE WHEN status = 'successful' THEN 1 ELSE 0 END) AS successful_transactions,
    SUM(CASE WHEN status = 'failed'     THEN 1 ELSE 0 END) AS failed_transactions,
    SUM(CASE WHEN status = 'pending'    THEN 1 ELSE 0 END) AS pending_transactions
FROM transactions
GROUP BY transaction_type;

-- Soru: Gün bazında başarılı işlem sayısı, toplam ve ortalama tutar nedir?
SELECT
    DATE(transaction_date) AS transaction_day,
    COUNT(*) AS total_transactions,
    SUM(amount) AS total_amount,
    ROUND(AVG(amount), 2) AS average_amount
FROM transactions
WHERE status = 'successful'
GROUP BY DATE(transaction_date)
ORDER BY transaction_day;

-- Soru: Genel işlem başarı oranı (%) nedir?
-- NULLIF, tablo boşsa sıfıra bölme hatasını önler.
SELECT
    COUNT(*) AS total_transactions,
    SUM(CASE WHEN status = 'successful' THEN 1 ELSE 0 END) AS successful_transactions,
    ROUND(
        100.0 * SUM(CASE WHEN status = 'successful' THEN 1 ELSE 0 END)
            / NULLIF(COUNT(*), 0),
        2
    ) AS success_rate_percent
FROM transactions;

-- Soru: Kanal bazında başarılı işlem hacmi nedir?
SELECT
    channel,
    COUNT(*) AS total_transactions,
    SUM(amount) AS total_amount,
    ROUND(AVG(amount), 2) AS average_amount
FROM transactions
WHERE status = 'successful'
GROUP BY channel
ORDER BY total_amount DESC;

-- Soru: İşlem türü ve durum kırılımında işlem sayısı ve tutarı nedir?
SELECT
    transaction_type,
    status,
    COUNT(*) AS total_transactions,
    SUM(amount) AS total_amount
FROM transactions
GROUP BY transaction_type, status
ORDER BY transaction_type, total_transactions DESC;
