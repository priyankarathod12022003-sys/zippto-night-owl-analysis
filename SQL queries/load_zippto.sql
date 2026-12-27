-- Load the Zippto Night Owl dataset (v1.1) into MySQL 8
-- Files are read from C:/Users/sumen/Downloads/zippto_night_owl_v1.1/
-- If your files are in another folder, use Find and Replace on that path (keep forward slashes).
--
-- MySQL Workbench needs OPT_LOCAL_INFILE=1 in
--   Edit Connection > Advanced > Others   (then reconnect)
--
-- Running this script again rebuilds the tables below from the files.

SET GLOBAL local_infile = 1;   -- needs an admin user such as root

CREATE DATABASE IF NOT EXISTS zippto CHARACTER SET utf8mb4;
USE zippto;

-- ---------- 1. Remove old copies (child tables first) ----------

DROP TABLE IF EXISTS cost_sheet;
DROP TABLE IF EXISTS orders_raw;
DROP TABLE IF EXISTS cost_rider_by_hour;
DROP TABLE IF EXISTS experiment_assignment;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS riders;
DROP TABLE IF EXISTS stores;

-- ---------- 2. Create tables ----------

CREATE TABLE stores (
  store_id      CHAR(6)     NOT NULL PRIMARY KEY,
  city          VARCHAR(50) NOT NULL,
  night_enabled BOOLEAN     NOT NULL      -- 1 = True, 0 = False
);

CREATE TABLE riders (
  rider_id CHAR(7)     NOT NULL PRIMARY KEY,
  city     VARCHAR(50) NOT NULL
);

CREATE TABLE customers (
  customer_id VARCHAR(10) NOT NULL PRIMARY KEY,
  city        VARCHAR(50) NOT NULL,
  signup_date DATE        NOT NULL
);

CREATE TABLE experiment_assignment (
  customer_id      VARCHAR(10) NOT NULL PRIMARY KEY,
  experiment_group VARCHAR(20) NOT NULL,   -- free_delivery or control
  assigned_at      DATE        NOT NULL,
  FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
);

CREATE TABLE cost_rider_by_hour (
    hour INT PRIMARY KEY,
    rider_cost_per_order DECIMAL(10,2)
);

CREATE TABLE orders_raw (
  row_id            INT           NOT NULL AUTO_INCREMENT PRIMARY KEY,  -- added: order_id repeats
  order_id          VARCHAR(12)   NOT NULL,
  customer_id       VARCHAR(10)   NOT NULL,   -- includes test customer C_TEST_QA
  store_id          CHAR(6)       NOT NULL,
  rider_id          CHAR(7)       NOT NULL,
  city              VARCHAR(50)   NOT NULL,   -- spellings kept as in the file
  created_at        VARCHAR(25)   NOT NULL,   -- text: UTC and IST values are mixed
  source_system     VARCHAR(20)   NOT NULL,
  status            VARCHAR(20)   NOT NULL,
  gmv               DECIMAL(10,2) NOT NULL,   -- negative on refund rows
  discount          DECIMAL(10,2) NOT NULL,
  delivery_fee      DECIMAL(10,2) NOT NULL,
  promo_code        VARCHAR(20),
  promised_minutes  INT           NOT NULL,
  delivered_minutes DECIMAL(5,1),
  is_test           BOOLEAN       NOT NULL,   -- 1 = True, 0 = False
  INDEX (order_id),
  INDEX (customer_id),
  FOREIGN KEY (store_id) REFERENCES stores (store_id),
  FOREIGN KEY (rider_id) REFERENCES riders (rider_id)
);

CREATE TABLE cost_sheet (
  gross_margin_on_goods              DECIMAL(5,4)  NOT NULL,
  packaging_cost_per_order           DECIMAL(10,2) NOT NULL,
  night_store_cost_per_store_per_night_inr DECIMAL(10,2) NOT NULL
);

-- ---------- 3. Load the CSV files (parent tables first) ----------

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Downloads/1797833337810-zippto_night_owl_v1.1 (1)/stores.csv'
INTO TABLE stores
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(store_id, city, @night_enabled)
SET night_enabled = (@night_enabled = 'True');

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Downloads/1797833337810-zippto_night_owl_v1.1 (1)/riders.csv'
INTO TABLE riders
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(rider_id, city);

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Downloads/1797833337810-zippto_night_owl_v1.1 (1)/customers.csv'
INTO TABLE customers
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(customer_id, city, signup_date);

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Downloads/1797833337810-zippto_night_owl_v1.1 (1)/experiment_assignment.csv'
INTO TABLE experiment_assignment
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(customer_id, experiment_group, assigned_at);

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Downloads/1797833337810-zippto_night_owl_v1.1 (1)/cost_rider_by_hour.csv'
INTO TABLE cost_rider_by_hour
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(hour,rider_cost_per_order);

LOAD DATA LOCAL INFILE 'C:/Users/DELL/Downloads/1797833337810-zippto_night_owl_v1.1 (1)/orders.csv'
INTO TABLE orders_raw
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, customer_id, store_id, rider_id, city, created_at, source_system,
 status, gmv, discount, delivery_fee, @promo_code, promised_minutes,
 @delivered_minutes, @is_test)
SET promo_code        = NULLIF(@promo_code, ''),
    delivered_minutes = NULLIF(@delivered_minutes, ''),
    is_test           = (@is_test = 'True');

-- cost_sheet.json holds only three numbers, so they are inserted directly
INSERT INTO cost_sheet VALUES (0.22, 7.00, 2300.00);

-- ---------- 4. Check: every row should say OK ----------

SELECT table_name, loaded_rows, expected_rows,
       IF(loaded_rows = expected_rows, 'OK', 'CHECK') AS result
FROM (
  SELECT 'stores' AS table_name, COUNT(*) AS loaded_rows, 28 AS expected_rows FROM stores
  UNION ALL
  SELECT 'riders' AS table_name, COUNT(*) AS loaded_rows, 240 AS expected_rows FROM riders
  UNION ALL
  SELECT 'customers' AS table_name, COUNT(*) AS loaded_rows, 42000 AS expected_rows FROM customers
  UNION ALL
  SELECT 'experiment_assignment' AS table_name, COUNT(*) AS loaded_rows, 42000 AS expected_rows FROM experiment_assignment
  UNION ALL
  SELECT 'cost_rider_by_hour' AS table_name, COUNT(*) AS loaded_rows, 24 AS expected_rows FROM cost_rider_by_hour
  UNION ALL
  SELECT 'orders_raw' AS table_name, COUNT(*) AS loaded_rows, 340249 AS expected_rows FROM orders_raw
  UNION ALL
  SELECT 'cost_sheet' AS table_name, COUNT(*) AS loaded_rows, 1 AS expected_rows FROM cost_sheet
) AS counts;


