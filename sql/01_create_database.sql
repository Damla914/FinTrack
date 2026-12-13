-- =============================================================
-- 01 · Veritabanı ve tabloların oluşturulması
-- CHECK kısıtları, Python generator'daki kategori değerleriyle aynıdır;
-- farklı bir değer girilmeye çalışılırsa MySQL kaydı reddeder (MySQL 8.0.16+).
-- =============================================================
CREATE DATABASE IF NOT EXISTS fintrack
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_turkish_ci;

USE fintrack;

CREATE TABLE IF NOT EXISTS customers (
    customer_id       INT AUTO_INCREMENT PRIMARY KEY,
    first_name        VARCHAR(50) NOT NULL,
    last_name         VARCHAR(50) NOT NULL,
    birth_date        DATE,
    city              VARCHAR(50),
    monthly_income    DECIMAL(12,2),
    registration_date DATE NOT NULL,
    status            VARCHAR(20) NOT NULL,

    CONSTRAINT chk_customers_status CHECK (status IN ('active', 'inactive')),
    CONSTRAINT chk_customers_income CHECK (monthly_income >= 0)
);

CREATE TABLE IF NOT EXISTS accounts (
    account_id   INT AUTO_INCREMENT PRIMARY KEY,
    customer_id  INT NOT NULL,
    account_type VARCHAR(50) NOT NULL,
    balance      DECIMAL(12,2) NOT NULL,
    currency     CHAR(3) NOT NULL,
    open_date    DATE NOT NULL,
    status       VARCHAR(20) NOT NULL,

    CONSTRAINT fk_accounts_customer FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_accounts_type   CHECK (account_type IN ('checking', 'savings', 'investment')),
    CONSTRAINT chk_accounts_status CHECK (status IN ('active', 'inactive'))
);

CREATE TABLE IF NOT EXISTS transactions (
    transaction_id    INT AUTO_INCREMENT PRIMARY KEY,
    account_id        INT NOT NULL,
    transaction_date  DATETIME NOT NULL,
    transaction_type  VARCHAR(30) NOT NULL,
    amount            DECIMAL(12,2) NOT NULL,
    merchant_category VARCHAR(50),
    channel           VARCHAR(30) NOT NULL,
    status            VARCHAR(20) NOT NULL,

    CONSTRAINT fk_transactions_account FOREIGN KEY (account_id)
        REFERENCES accounts(account_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_transactions_type    CHECK (transaction_type IN ('income', 'expense', 'transfer')),
    CONSTRAINT chk_transactions_channel CHECK (channel IN ('atm', 'branch', 'pos', 'mobile', 'web')),
    CONSTRAINT chk_transactions_status  CHECK (status IN ('successful', 'pending', 'failed')),
    CONSTRAINT chk_transactions_amount  CHECK (amount > 0),
    -- Harcama kategorisi yalnızca expense işlemlerinde dolu olabilir.
    CONSTRAINT chk_transactions_category CHECK (
        transaction_type = 'expense' OR merchant_category IS NULL
    ),

    -- Tarihe göre filtreleme/gruplama sık yapıldığı için index
    INDEX idx_transactions_date (transaction_date)
);

CREATE TABLE IF NOT EXISTS loans (
    loan_id       INT AUTO_INCREMENT PRIMARY KEY,
    customer_id   INT NOT NULL,
    loan_type     VARCHAR(30) NOT NULL,
    loan_amount   DECIMAL(12,2) NOT NULL,
    interest_rate DECIMAL(5,2) NOT NULL,
    start_date    DATE NOT NULL,
    due_date      DATE NOT NULL,
    status        VARCHAR(20) NOT NULL,

    CONSTRAINT fk_loans_customer FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_loans_type   CHECK (loan_type IN ('personal', 'housing', 'vehicle', 'education')),
    CONSTRAINT chk_loans_status CHECK (status IN ('active', 'closed', 'defaulted')),
    CONSTRAINT chk_loans_amount CHECK (loan_amount > 0),
    CONSTRAINT chk_loans_dates  CHECK (due_date > start_date)
);

CREATE TABLE IF NOT EXISTS payments (
    payment_id     INT AUTO_INCREMENT PRIMARY KEY,
    loan_id        INT NOT NULL,
    payment_date   DATE NOT NULL,
    amount         DECIMAL(12,2) NOT NULL,
    payment_status VARCHAR(20) NOT NULL,

    CONSTRAINT fk_payments_loan FOREIGN KEY (loan_id)
        REFERENCES loans(loan_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_payments_status CHECK (payment_status IN ('completed', 'pending', 'failed')),
    CONSTRAINT chk_payments_amount CHECK (amount > 0)
);

-- Kontrol: tablolar ve yapıları
SHOW TABLES;
DESCRIBE customers;
DESCRIBE accounts;
DESCRIBE transactions;
DESCRIBE loans;
DESCRIBE payments;
