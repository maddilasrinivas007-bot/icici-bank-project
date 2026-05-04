-- =============================================
-- DWH LAYER - DIMENSION & FACT TABLES
-- =============================================

-- 29. Create DIM_DATE (2015 - 2027)
CREATE OR REPLACE TABLE ICICI_BANK.ICICI.DIM_DATE (
    date_key INT,
    full_date DATE,
    day_of_week SMALLINT,
    day_name VARCHAR(10),
    day_of_month SMALLINT,
    day_of_year SMALLINT,
    week_of_year SMALLINT,
    month_number SMALLINT,
    month_name VARCHAR(10),
    month_short VARCHAR(3),
    quarter SMALLINT,
    quarter_name VARCHAR(5),
    year_number INT,
    year_month VARCHAR(7),
    year_quarter VARCHAR(7),
    is_weekend BOOLEAN,
    is_month_start BOOLEAN,
    is_month_end BOOLEAN,
    is_quarter_start BOOLEAN,
    is_quarter_end BOOLEAN,
    is_year_start BOOLEAN,
    is_year_end BOOLEAN,
    fiscal_year INT,
    fiscal_quarter SMALLINT
);

INSERT INTO ICICI_BANK.ICICI.DIM_DATE
WITH date_spine AS (
    SELECT DATEADD(DAY, SEQ4(), '2015-01-01')::DATE AS full_date
    FROM TABLE(GENERATOR(ROWCOUNT => 4749))
)
SELECT
    TO_NUMBER(TO_CHAR(full_date, 'YYYYMMDD')),
    full_date,
    DAYOFWEEKISO(full_date),
    DAYNAME(full_date),
    DAY(full_date),
    DAYOFYEAR(full_date),
    WEEKOFYEAR(full_date),
    MONTH(full_date),
    MONTHNAME(full_date),
    LEFT(MONTHNAME(full_date), 3),
    QUARTER(full_date),
    'Q' || QUARTER(full_date),
    YEAR(full_date),
    TO_CHAR(full_date, 'YYYY-MM'),
    YEAR(full_date) || '-Q' || QUARTER(full_date),
    CASE WHEN DAYOFWEEKISO(full_date) IN (6, 7) THEN TRUE ELSE FALSE END,
    CASE WHEN DAY(full_date) = 1 THEN TRUE ELSE FALSE END,
    CASE WHEN full_date = LAST_DAY(full_date) THEN TRUE ELSE FALSE END,
    CASE WHEN DAY(full_date) = 1 AND MONTH(full_date) IN (1,4,7,10) THEN TRUE ELSE FALSE END,
    CASE WHEN full_date = LAST_DAY(full_date) AND MONTH(full_date) IN (3,6,9,12) THEN TRUE ELSE FALSE END,
    CASE WHEN MONTH(full_date) = 1 AND DAY(full_date) = 1 THEN TRUE ELSE FALSE END,
    CASE WHEN MONTH(full_date) = 12 AND DAY(full_date) = 31 THEN TRUE ELSE FALSE END,
    CASE WHEN MONTH(full_date) >= 4 THEN YEAR(full_date) + 1 ELSE YEAR(full_date) END,
    CASE WHEN MONTH(full_date) >= 4 THEN CEIL((MONTH(full_date) - 3) / 3.0) ELSE CEIL((MONTH(full_date) + 9) / 3.0) END
FROM date_spine;

-- 30. Create DIM_CUSTOMER
CREATE OR REPLACE TABLE ICICI_BANK.ICICI.DIM_CUSTOMER (
    customer_sk INT AUTOINCREMENT,
    customer_hk CHAR(32),
    src_customer_id VARCHAR(50),
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    full_name VARCHAR(200),
    date_of_birth DATE,
    age SMALLINT,
    gender VARCHAR(10),
    email VARCHAR(200),
    phone VARCHAR(30),
    city VARCHAR(100),
    region VARCHAR(100),
    country_code CHAR(2),
    credit_score SMALLINT,
    credit_score_band VARCHAR(20),
    customer_segment VARCHAR(50),
    acquisition_channel VARCHAR(50),
    created_date DATE,
    tenure_months INT,
    status VARCHAR(20),
    is_deleted BOOLEAN,
    effective_from_ts TIMESTAMP,
    effective_to_ts TIMESTAMP,
    is_current BOOLEAN,
    dwh_load_ts TIMESTAMP
);

INSERT INTO ICICI_BANK.ICICI.DIM_CUSTOMER (customer_hk, src_customer_id, first_name, last_name, full_name, date_of_birth, age, gender, email, phone, city, region, country_code, credit_score, credit_score_band, customer_segment, acquisition_channel, created_date, tenure_months, status, is_deleted, effective_from_ts, effective_to_ts, is_current, dwh_load_ts)
SELECT
    customer_hk, src_customer_id, first_name, last_name, full_name, date_of_birth,
    DATEDIFF(YEAR, date_of_birth, CURRENT_DATE()),
    gender, email, phone, city, region, country_code, credit_score,
    CASE WHEN credit_score >= 750 THEN 'EXCELLENT' WHEN credit_score >= 700 THEN 'GOOD' WHEN credit_score >= 650 THEN 'FAIR' WHEN credit_score >= 600 THEN 'POOR' WHEN credit_score IS NOT NULL THEN 'VERY_POOR' ELSE 'UNKNOWN' END,
    customer_segment, acquisition_channel, created_date,
    DATEDIFF(MONTH, created_date, CURRENT_DATE()),
    status, is_deleted, effective_from_ts, effective_to_ts, is_current, CURRENT_TIMESTAMP()
FROM ICICI_BANK.ICICI.INT_CUSTOMER WHERE is_current = TRUE;

-- 31. Create DIM_ACCOUNT
CREATE OR REPLACE TABLE ICICI_BANK.ICICI.DIM_ACCOUNT (
    account_sk INT AUTOINCREMENT,
    account_hk CHAR(32),
    customer_hk CHAR(32),
    src_account_id VARCHAR(50),
    account_type VARCHAR(50),
    currency_code CHAR(3),
    open_date DATE,
    close_date DATE,
    account_age_months INT,
    status VARCHAR(20),
    interest_rate DECIMAL(10,4),
    credit_limit DECIMAL(18,2),
    branch_code VARCHAR(20),
    product_code VARCHAR(50),
    is_deleted BOOLEAN,
    effective_from_ts TIMESTAMP,
    effective_to_ts TIMESTAMP,
    is_current BOOLEAN,
    dwh_load_ts TIMESTAMP
);

INSERT INTO ICICI_BANK.ICICI.DIM_ACCOUNT (account_hk, customer_hk, src_account_id, account_type, currency_code, open_date, close_date, account_age_months, status, interest_rate, credit_limit, branch_code, product_code, is_deleted, effective_from_ts, effective_to_ts, is_current, dwh_load_ts)
SELECT
    account_hk, customer_hk, src_account_id, account_type, currency_code,
    open_date, close_date,
    DATEDIFF(MONTH, open_date, COALESCE(close_date, CURRENT_DATE())),
    status, interest_rate, credit_limit, branch_code, product_code,
    is_deleted, effective_from_ts, effective_to_ts, is_current, CURRENT_TIMESTAMP()
FROM ICICI_BANK.ICICI.INT_ACCOUNT WHERE is_current = TRUE;

-- 32. Create FACT_TRANSACTION
CREATE OR REPLACE TABLE ICICI_BANK.ICICI.FACT_TRANSACTION (
    transaction_hk CHAR(32),
    account_hk CHAR(32),
    transaction_date_key INT,
    value_date_key INT,
    src_transaction_id VARCHAR(100),
    transaction_type VARCHAR(30),
    amount DECIMAL(18,2),
    abs_amount DECIMAL(18,2),
    currency_code CHAR(3),
    base_currency_amount DECIMAL(18,2),
    fx_rate DECIMAL(18,6),
    channel_code VARCHAR(30),
    branch_code VARCHAR(20),
    balance_after DECIMAL(18,2),
    reference_no VARCHAR(100),
    description VARCHAR(500),
    is_credit BOOLEAN,
    is_debit BOOLEAN,
    dwh_load_ts TIMESTAMP
);

INSERT INTO ICICI_BANK.ICICI.FACT_TRANSACTION
SELECT
    transaction_hk, account_hk,
    TO_NUMBER(TO_CHAR(transaction_date, 'YYYYMMDD')),
    TO_NUMBER(TO_CHAR(value_date, 'YYYYMMDD')),
    src_transaction_id, transaction_type, amount, abs_amount, currency_code,
    base_currency_amount, fx_rate, channel_code, branch_code, balance_after,
    reference_no, description,
    CASE WHEN transaction_type = 'CREDIT' THEN TRUE ELSE FALSE END,
    CASE WHEN transaction_type IN ('DEBIT', 'FEE') THEN TRUE ELSE FALSE END,
    CURRENT_TIMESTAMP()
FROM ICICI_BANK.ICICI.INT_TRANSACTION;

-- 33. Create FACT_LOAN
CREATE OR REPLACE TABLE ICICI_BANK.ICICI.FACT_LOAN (
    loan_hk CHAR(32),
    account_hk CHAR(32),
    src_loan_id VARCHAR(50),
    disbursement_date_key INT,
    due_date_key INT,
    paid_date_key INT,
    disbursement_amount DECIMAL(18,2),
    outstanding_principal DECIMAL(18,2),
    emi_amount DECIMAL(18,2),
    installment_number SMALLINT,
    days_past_due SMALLINT,
    loan_term_months SMALLINT,
    interest_rate DECIMAL(10,4),
    is_overdue BOOLEAN,
    dpd_bucket VARCHAR(20),
    dwh_load_ts TIMESTAMP
);

INSERT INTO ICICI_BANK.ICICI.FACT_LOAN
SELECT
    loan_hk, account_hk, src_loan_id,
    TO_NUMBER(TO_CHAR(disbursement_date, 'YYYYMMDD')),
    TO_NUMBER(TO_CHAR(due_date, 'YYYYMMDD')),
    CASE WHEN paid_date IS NOT NULL THEN TO_NUMBER(TO_CHAR(paid_date, 'YYYYMMDD')) ELSE NULL END,
    disbursement_amount, outstanding_principal, emi_amount, installment_number,
    days_past_due, loan_term_months, interest_rate,
    CASE WHEN days_past_due > 0 THEN TRUE ELSE FALSE END,
    CASE WHEN days_past_due = 0 THEN 'CURRENT' WHEN days_past_due BETWEEN 1 AND 30 THEN '1-30 DPD' WHEN days_past_due BETWEEN 31 AND 60 THEN '31-60 DPD' WHEN days_past_due BETWEEN 61 AND 90 THEN '61-90 DPD' ELSE '90+ DPD' END,
    CURRENT_TIMESTAMP()
FROM ICICI_BANK.ICICI.INT_LOAN;

-- 34. Create FACT_GL_ENTRY
CREATE OR REPLACE TABLE ICICI_BANK.ICICI.FACT_GL_ENTRY (
    gl_entry_hk CHAR(32),
    posting_date_key INT,
    src_gl_entry_id VARCHAR(100),
    gl_account_code VARCHAR(50),
    gl_account_name VARCHAR(200),
    gl_category VARCHAR(30),
    amount DECIMAL(18,2),
    debit_credit CHAR(1),
    cost_center VARCHAR(50),
    product_code VARCHAR(50),
    branch_code VARCHAR(20),
    currency_code CHAR(3),
    base_currency_amount DECIMAL(18,2),
    is_revenue BOOLEAN,
    is_cost BOOLEAN,
    dwh_load_ts TIMESTAMP
);

INSERT INTO ICICI_BANK.ICICI.FACT_GL_ENTRY
SELECT
    gl_entry_hk,
    TO_NUMBER(TO_CHAR(posting_date, 'YYYYMMDD')),
    src_gl_entry_id, gl_account_code, gl_account_name, gl_category,
    amount, debit_credit, cost_center, product_code, branch_code,
    currency_code, base_currency_amount, is_revenue, is_cost, CURRENT_TIMESTAMP()
FROM ICICI_BANK.ICICI.INT_GL_ENTRY;

-- =============================================
-- VERIFY DWH LAYER DATA
-- =============================================
SELECT 'DIM_DATE' AS TBL, COUNT(*) AS ROW_COUNT FROM ICICI_BANK.ICICI.DIM_DATE;
SELECT * FROM ICICI_BANK.ICICI.DIM_DATE WHERE year_number = 2025 AND month_number = 3 LIMIT 5;
SELECT * FROM ICICI_BANK.ICICI.DIM_CUSTOMER;
SELECT * FROM ICICI_BANK.ICICI.DIM_ACCOUNT;
SELECT * FROM ICICI_BANK.ICICI.FACT_TRANSACTION;
SELECT * FROM ICICI_BANK.ICICI.FACT_LOAN;
SELECT * FROM ICICI_BANK.ICICI.FACT_GL_ENTRY;

-- =============================================
-- STORED PROCEDURES - DWH LAYER LOADING
-- =============================================

-- 35. Procedure to load DIM_DATE
CREATE OR REPLACE PROCEDURE ICICI_BANK.ICICI.SP_LOAD_DIM_DATE()
RETURNS STRING LANGUAGE SQL EXECUTE AS CALLER
AS $$ BEGIN
    TRUNCATE TABLE ICICI_BANK.ICICI.DIM_DATE;
    INSERT INTO ICICI_BANK.ICICI.DIM_DATE
    WITH date_spine AS (SELECT DATEADD(DAY, SEQ4(), '2015-01-01')::DATE AS full_date FROM TABLE(GENERATOR(ROWCOUNT => 4749)))
    SELECT TO_NUMBER(TO_CHAR(full_date, 'YYYYMMDD')), full_date, DAYOFWEEKISO(full_date), DAYNAME(full_date),
        DAY(full_date), DAYOFYEAR(full_date), WEEKOFYEAR(full_date), MONTH(full_date), MONTHNAME(full_date),
        LEFT(MONTHNAME(full_date), 3), QUARTER(full_date), 'Q' || QUARTER(full_date), YEAR(full_date),
        TO_CHAR(full_date, 'YYYY-MM'), YEAR(full_date) || '-Q' || QUARTER(full_date),
        CASE WHEN DAYOFWEEKISO(full_date) IN (6,7) THEN TRUE ELSE FALSE END,
        CASE WHEN DAY(full_date) = 1 THEN TRUE ELSE FALSE END,
        CASE WHEN full_date = LAST_DAY(full_date) THEN TRUE ELSE FALSE END,
        CASE WHEN DAY(full_date) = 1 AND MONTH(full_date) IN (1,4,7,10) THEN TRUE ELSE FALSE END,
        CASE WHEN full_date = LAST_DAY(full_date) AND MONTH(full_date) IN (3,6,9,12) THEN TRUE ELSE FALSE END,
        CASE WHEN MONTH(full_date) = 1 AND DAY(full_date) = 1 THEN TRUE ELSE FALSE END,
        CASE WHEN MONTH(full_date) = 12 AND DAY(full_date) = 31 THEN TRUE ELSE FALSE END,
        CASE WHEN MONTH(full_date) >= 4 THEN YEAR(full_date) + 1 ELSE YEAR(full_date) END,
        CASE WHEN MONTH(full_date) >= 4 THEN CEIL((MONTH(full_date) - 3) / 3.0) ELSE CEIL((MONTH(full_date) + 9) / 3.0) END
    FROM date_spine;
    RETURN 'DIM_DATE loaded successfully - 4749 rows';
END; $$;

-- 36. Procedure to load DIM_CUSTOMER
CREATE OR REPLACE PROCEDURE ICICI_BANK.ICICI.SP_LOAD_DIM_CUSTOMER()
RETURNS STRING LANGUAGE SQL EXECUTE AS CALLER
AS $$ BEGIN
    TRUNCATE TABLE ICICI_BANK.ICICI.DIM_CUSTOMER;
    INSERT INTO ICICI_BANK.ICICI.DIM_CUSTOMER (customer_hk, src_customer_id, first_name, last_name, full_name, date_of_birth, age, gender, email, phone, city, region, country_code, credit_score, credit_score_band, customer_segment, acquisition_channel, created_date, tenure_months, status, is_deleted, effective_from_ts, effective_to_ts, is_current, dwh_load_ts)
    SELECT customer_hk, src_customer_id, first_name, last_name, full_name, date_of_birth,
        DATEDIFF(YEAR, date_of_birth, CURRENT_DATE()), gender, email, phone, city, region, country_code, credit_score,
        CASE WHEN credit_score >= 750 THEN 'EXCELLENT' WHEN credit_score >= 700 THEN 'GOOD' WHEN credit_score >= 650 THEN 'FAIR' WHEN credit_score >= 600 THEN 'POOR' WHEN credit_score IS NOT NULL THEN 'VERY_POOR' ELSE 'UNKNOWN' END,
        customer_segment, acquisition_channel, created_date, DATEDIFF(MONTH, created_date, CURRENT_DATE()),
        status, is_deleted, effective_from_ts, effective_to_ts, is_current, CURRENT_TIMESTAMP()
    FROM ICICI_BANK.ICICI.INT_CUSTOMER WHERE is_current = TRUE;
    RETURN 'DIM_CUSTOMER loaded successfully';
END; $$;

-- 37. Procedure to load DIM_ACCOUNT
CREATE OR REPLACE PROCEDURE ICICI_BANK.ICICI.SP_LOAD_DIM_ACCOUNT()
RETURNS STRING LANGUAGE SQL EXECUTE AS CALLER
AS $$ BEGIN
    TRUNCATE TABLE ICICI_BANK.ICICI.DIM_ACCOUNT;
    INSERT INTO ICICI_BANK.ICICI.DIM_ACCOUNT (account_hk, customer_hk, src_account_id, account_type, currency_code, open_date, close_date, account_age_months, status, interest_rate, credit_limit, branch_code, product_code, is_deleted, effective_from_ts, effective_to_ts, is_current, dwh_load_ts)
    SELECT account_hk, customer_hk, src_account_id, account_type, currency_code, open_date, close_date,
        DATEDIFF(MONTH, open_date, COALESCE(close_date, CURRENT_DATE())),
        status, interest_rate, credit_limit, branch_code, product_code,
        is_deleted, effective_from_ts, effective_to_ts, is_current, CURRENT_TIMESTAMP()
    FROM ICICI_BANK.ICICI.INT_ACCOUNT WHERE is_current = TRUE;
    RETURN 'DIM_ACCOUNT loaded successfully';
END; $$;

-- 38. Procedure to load FACT_TRANSACTION
CREATE OR REPLACE PROCEDURE ICICI_BANK.ICICI.SP_LOAD_FACT_TRANSACTION()
RETURNS STRING LANGUAGE SQL EXECUTE AS CALLER
AS $$ BEGIN
    TRUNCATE TABLE ICICI_BANK.ICICI.FACT_TRANSACTION;
    INSERT INTO ICICI_BANK.ICICI.FACT_TRANSACTION
    SELECT transaction_hk, account_hk, TO_NUMBER(TO_CHAR(transaction_date, 'YYYYMMDD')),
        TO_NUMBER(TO_CHAR(value_date, 'YYYYMMDD')), src_transaction_id, transaction_type,
        amount, abs_amount, currency_code, base_currency_amount, fx_rate, channel_code,
        branch_code, balance_after, reference_no, description,
        CASE WHEN transaction_type = 'CREDIT' THEN TRUE ELSE FALSE END,
        CASE WHEN transaction_type IN ('DEBIT', 'FEE') THEN TRUE ELSE FALSE END, CURRENT_TIMESTAMP()
    FROM ICICI_BANK.ICICI.INT_TRANSACTION;
    RETURN 'FACT_TRANSACTION loaded successfully';
END; $$;

-- 39. Procedure to load FACT_LOAN
CREATE OR REPLACE PROCEDURE ICICI_BANK.ICICI.SP_LOAD_FACT_LOAN()
RETURNS STRING LANGUAGE SQL EXECUTE AS CALLER
AS $$ BEGIN
    TRUNCATE TABLE ICICI_BANK.ICICI.FACT_LOAN;
    INSERT INTO ICICI_BANK.ICICI.FACT_LOAN
    SELECT loan_hk, account_hk, src_loan_id, TO_NUMBER(TO_CHAR(disbursement_date, 'YYYYMMDD')),
        TO_NUMBER(TO_CHAR(due_date, 'YYYYMMDD')),
        CASE WHEN paid_date IS NOT NULL THEN TO_NUMBER(TO_CHAR(paid_date, 'YYYYMMDD')) ELSE NULL END,
        disbursement_amount, outstanding_principal, emi_amount, installment_number,
        days_past_due, loan_term_months, interest_rate,
        CASE WHEN days_past_due > 0 THEN TRUE ELSE FALSE END,
        CASE WHEN days_past_due = 0 THEN 'CURRENT' WHEN days_past_due BETWEEN 1 AND 30 THEN '1-30 DPD' WHEN days_past_due BETWEEN 31 AND 60 THEN '31-60 DPD' WHEN days_past_due BETWEEN 61 AND 90 THEN '61-90 DPD' ELSE '90+ DPD' END,
        CURRENT_TIMESTAMP()
    FROM ICICI_BANK.ICICI.INT_LOAN;
    RETURN 'FACT_LOAN loaded successfully';
END; $$;

-- 40. Procedure to load FACT_GL_ENTRY
CREATE OR REPLACE PROCEDURE ICICI_BANK.ICICI.SP_LOAD_FACT_GL_ENTRY()
RETURNS STRING LANGUAGE SQL EXECUTE AS CALLER
AS $$ BEGIN
    TRUNCATE TABLE ICICI_BANK.ICICI.FACT_GL_ENTRY;
    INSERT INTO ICICI_BANK.ICICI.FACT_GL_ENTRY
    SELECT gl_entry_hk, TO_NUMBER(TO_CHAR(posting_date, 'YYYYMMDD')),
        src_gl_entry_id, gl_account_code, gl_account_name, gl_category,
        amount, debit_credit, cost_center, product_code, branch_code,
        currency_code, base_currency_amount, is_revenue, is_cost, CURRENT_TIMESTAMP()
    FROM ICICI_BANK.ICICI.INT_GL_ENTRY;
    RETURN 'FACT_GL_ENTRY loaded successfully';
END; $$;

-- =============================================
-- EXECUTE DWH LAYER PROCEDURES
-- =============================================
CALL ICICI_BANK.ICICI.SP_LOAD_DIM_DATE();
CALL ICICI_BANK.ICICI.SP_LOAD_DIM_CUSTOMER();
CALL ICICI_BANK.ICICI.SP_LOAD_DIM_ACCOUNT();
CALL ICICI_BANK.ICICI.SP_LOAD_FACT_TRANSACTION();
CALL ICICI_BANK.ICICI.SP_LOAD_FACT_LOAN();
CALL ICICI_BANK.ICICI.SP_LOAD_FACT_GL_ENTRY();

-- =============================================
-- VERIFY DATA AFTER DWH PROCEDURE CALLS
-- =============================================
SELECT * FROM ICICI_BANK.ICICI.DIM_DATE WHERE year_number = 2025 AND month_number = 3 LIMIT 5;
SELECT * FROM ICICI_BANK.ICICI.DIM_CUSTOMER;
SELECT * FROM ICICI_BANK.ICICI.DIM_ACCOUNT;
SELECT * FROM ICICI_BANK.ICICI.FACT_TRANSACTION;
SELECT * FROM ICICI_BANK.ICICI.FACT_LOAN;
SELECT * FROM ICICI_BANK.ICICI.FACT_GL_ENTRY;
