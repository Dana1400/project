CREATE DATABASE Customers_transactions;

SET SQL_SAFE_UPDATES = 0;

UPDATE customers SET Gender = NULL WHERE Gender ='';
UPDATE customers SET Age = NULL WHERE Age ='';
ALTER TABLE Customers MODIFY AGE INT NULL;

SELECT * FROM Customers;
SELECT * FROM Transactions;

CREATE TABLE Transactions
(date_new DATE, 
Id_check INT,
ID_client INT,
Count_products DECIMAL(10,3),
Sum_payment DECIMAL(10,2)
);

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\ TRANSACTIONS_final.csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE 'secure_file_priv';

-- 1.Клиенты с операциями в каждом месяце в течение года
WITH ActiveClients AS (
    SELECT ID_client
    FROM Transactions
    WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY ID_client
    HAVING COUNT(DISTINCT DATE_FORMAT(date_new, '%Y-%m')) = 12
)


SELECT 
    t.ID_client,
    COUNT(*) AS total_operations,
    ROUND(SUM(t.Sum_payment), 2) AS total_payment,
    ROUND(SUM(t.Sum_payment) / COUNT(*), 2) AS avg_check,
    ROUND(SUM(t.Sum_payment) / 12, 2) AS avg_monthly_purchase
FROM Transactions t
JOIN ActiveClients ac ON t.ID_client = ac.ID_client
WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY t.ID_client
ORDER BY t.ID_client;


-- 2.1 Общие суммы и кол-во операций за год
WITH YearTotals AS (
    SELECT 
        COUNT(*) AS total_ops,
        SUM(Sum_payment) AS total_sum
    FROM Transactions
    WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
),

-- 2.2 Метрики по месяцам
MonthlyStats AS (
    SELECT 
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        COUNT(*) AS ops_month,
        SUM(Sum_payment) AS sum_month,
        COUNT(DISTINCT ID_client) AS unique_clients,
        ROUND(SUM(Sum_payment) / COUNT(*), 2) AS avg_check
    FROM Transactions
    WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m')
),

-- 2.3 Метрики по полу и месяцу
MonthlyGenderStats AS (
    SELECT 
        DATE_FORMAT(t.date_new, '%Y-%m') AS month,
        COALESCE(c.Gender, 'NA') AS gender,
        COUNT(*) AS ops_count,
        SUM(t.Sum_payment) AS total_payment
    FROM Transactions t
    LEFT JOIN Customers c ON t.ID_client = c.ID_client
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY month, gender
),

-- 2.4 Общие показатели по полу и месяцу
MonthlyTotals AS (
    SELECT 
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        COUNT(*) AS total_ops,
        SUM(Sum_payment) AS total_sum
    FROM Transactions
    WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY month
)

-- 2.5 Финальная выборка
SELECT 
    ms.month,
    ms.avg_check,
    ms.ops_month,
    ms.unique_clients,
    ROUND(ms.ops_month * 100.0 / yt.total_ops, 2) AS percent_ops_of_year,
    ROUND(ms.sum_month * 100.0 / yt.total_sum, 2) AS percent_sum_of_year,
    mgs.gender,
    mgs.ops_count,
    mgs.total_payment,
    ROUND(mgs.ops_count * 100.0 / mt.total_ops, 2) AS percent_ops_by_gender,
    ROUND(mgs.total_payment * 100.0 / mt.total_sum, 2) AS percent_payment_by_gender
FROM MonthlyStats ms
JOIN YearTotals yt ON 1 = 1
JOIN MonthlyGenderStats mgs ON ms.month = mgs.month
JOIN MonthlyTotals mt ON ms.month = mt.month
ORDER BY ms.month, mgs.gender;



-- 3.1 Назначаем возрастные группы
WITH CustomersWithAgeGroup AS (
    SELECT 
        ID_client,
        CASE 
            WHEN Age IS NULL THEN 'NA'
            WHEN Age BETWEEN 0 AND 19 THEN '0-19'
            WHEN Age BETWEEN 20 AND 29 THEN '20-29'
            WHEN Age BETWEEN 30 AND 39 THEN '30-39'
            WHEN Age BETWEEN 40 AND 49 THEN '40-49'
            WHEN Age BETWEEN 50 AND 59 THEN '50-59'
            ELSE '60+'
        END AS age_group
    FROM Customers
),

-- 3.2 Общая сумма и количество за весь период по возрастным группам
YearlyAgeStats AS (
    SELECT 
        cwag.age_group,
        COUNT(*) AS total_operations,
        ROUND(SUM(t.Sum_payment), 2) AS total_sum
    FROM Transactions t
    JOIN CustomersWithAgeGroup cwag ON t.ID_client = cwag.ID_client
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY cwag.age_group
),

-- 3.3 Поквартальная статистика
QuarterlyStats AS (
    SELECT 
        CASE 
            WHEN QUARTER(date_new) = 1 THEN 'Q1'
            WHEN QUARTER(date_new) = 2 THEN 'Q2'
            WHEN QUARTER(date_new) = 3 THEN 'Q3'
            WHEN QUARTER(date_new) = 4 THEN 'Q4'
        END AS quarter,
        cwag.age_group,
        COUNT(*) AS operations_q,
        ROUND(SUM(t.Sum_payment), 2) AS sum_q
    FROM Transactions t
    JOIN CustomersWithAgeGroup cwag ON t.ID_client = cwag.ID_client
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY quarter, cwag.age_group
)

-- 3.4 Итог: год + кварталы
SELECT 
    y.age_group,
    y.total_operations,
    y.total_sum,
    q.quarter,
    q.operations_q,
    q.sum_q,
    ROUND(q.operations_q * 100.0 / y.total_operations, 2) AS percent_ops_q,
    ROUND(q.sum_q * 100.0 / y.total_sum, 2) AS percent_sum_q
FROM YearlyAgeStats y
JOIN QuarterlyStats q ON y.age_group = q.age_group
ORDER BY y.age_group, q.quarter;
