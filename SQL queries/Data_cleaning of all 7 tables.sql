-- M1
-- ORDERS_RAW TABLE CLEANING
-- check total rows and duplicate order ids
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS unique_orders,
    COUNT(*) - COUNT(DISTINCT order_id) AS duplicate_rows
FROM orders_raw;

-- Check missing values in all 16 columns
SELECT
    SUM(row_id IS NULL) AS missing_row_id,
    SUM(order_id IS NULL OR TRIM(order_id) = '') AS missing_order_id,
    SUM(customer_id IS NULL OR TRIM(customer_id) = '') AS missing_customer_id,
    SUM(store_id IS NULL OR TRIM(store_id) = '') AS missing_store_id,
    SUM(rider_id IS NULL OR TRIM(rider_id) = '') AS missing_rider_id,
    SUM(city IS NULL OR TRIM(city) = '') AS missing_city,
    SUM(created_at IS NULL OR TRIM(created_at) = '') AS missing_created_at,
    SUM(source_system IS NULL OR TRIM(source_system) = '') AS missing_source_system,
    SUM(status IS NULL OR TRIM(status) = '') AS missing_status,
    SUM(gmv IS NULL) AS missing_gmv,
    SUM(discount IS NULL) AS missing_discount,
    SUM(delivery_fee IS NULL) AS missing_delivery_fee,
    SUM(promo_code IS NULL OR TRIM(promo_code) = '') AS missing_promo_code,
    SUM(promised_minutes IS NULL) AS missing_promised_minutes,
    SUM(delivered_minutes IS NULL) AS missing_delivered_minutes,
    SUM(is_test IS NULL) AS missing_is_test
FROM orders_raw;

-- Check missing promo_code against order status
SELECT
    status,
    COUNT(*) AS total_orders,
    SUM(promo_code IS NULL OR TRIM(promo_code) = '') AS missing_promo,
    SUM(promo_code IS NOT NULL AND TRIM(promo_code) <> '') AS available_promo
FROM orders_raw
GROUP BY status;

-- Check missing delivered_minutes
SELECT
    status,
    COUNT(*) AS total_orders,
    SUM(delivered_minutes IS NULL) AS missing_delivery_time,
    SUM(delivered_minutes IS NOT NULL) AS available_delivery_time
FROM orders_raw
GROUP BY status;

-- Check duplicate row_id
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT row_id) AS unique_row_ids,
    COUNT(*) - COUNT(DISTINCT row_id) AS duplicate_row_ids
FROM orders_raw;

-- Check text consistency
SELECT DISTINCT city
FROM orders_raw
ORDER BY city;
-- Create a cleaned city column
SELECT
    city,
    COUNT(*) AS total_records
FROM orders_city_clean
GROUP BY city
ORDER BY city;

-- source_system
SELECT
    source_system,
    COUNT(*) AS total_records
FROM orders_raw
GROUP BY source_system;

-- Check status values
SELECT
    status,
    COUNT(*) AS total_records
FROM orders_raw
GROUP BY status;

-- Check gmv values
SELECT
    MIN(gmv) AS minimum_gmv,
    MAX(gmv) AS maximum_gmv,
    AVG(gmv) AS average_gmv,
    SUM(gmv < 0) AS negative_gmv_count,
    SUM(gmv = 0) AS zero_gmv_count
FROM orders_raw;

-- Check negative GMV against status
SELECT
    status,
    COUNT(*) AS total_records,
    SUM(gmv < 0) AS negative_gmv_records,
    SUM(gmv >= 0) AS non_negative_gmv_records
FROM orders_raw
GROUP BY status;

-- Check discount
SELECT
    MIN(discount) AS minimum_discount,
    MAX(discount) AS maximum_discount,
    AVG(discount) AS average_discount,
    SUM(discount < 0) AS negative_discount_count,
    SUM(discount = 0) AS zero_discount_count
FROM orders_raw;

-- Check discount against GMV
SELECT
    COUNT(*) AS invalid_discount_rows
FROM orders_raw
WHERE discount > gmv
AND status <> 'REFUNDED';

-- Identify the 171 affected rows
SELECT
    order_id,
    status,
    city,
    gmv,
    discount,
    delivery_fee,
    source_system
FROM orders_raw
WHERE discount > gmv
AND status <> 'REFUNDED'
ORDER BY discount DESC;

-- Check whether these records are duplicated orders
SELECT
    order_id,
    COUNT(*) AS record_count,
    MIN(gmv) AS min_gmv,
    MAX(gmv) AS max_gmv,
    MIN(discount) AS min_discount,
    MAX(discount) AS max_discount
FROM orders_raw
WHERE discount > gmv
AND status <> 'REFUNDED'
GROUP BY order_id
HAVING COUNT(*) > 1;

-- Check the 168 unique suspicious orders
SELECT
    status,
    COUNT(*) AS affected_orders,
    SUM(gmv = 1) AS gmv_equal_to_1,
    MIN(gmv) AS minimum_gmv,
    MAX(gmv) AS maximum_gmv,
    MIN(discount) AS minimum_discount,
    MAX(discount) AS maximum_discount
FROM orders_dedup
WHERE discount > gmv
AND status <> 'REFUNDED'
GROUP BY status;

-- Check delivery_fee
SELECT
    MIN(delivery_fee) AS minimum_fee,
    MAX(delivery_fee) AS maximum_fee,
    SUM(delivery_fee IS NULL) AS missing_fees,
    SUM(delivery_fee < 0) AS negative_fees
FROM orders_raw;

-- promised_minutes
SELECT
    MIN(promised_minutes) AS minimum_minutes,
    MAX(promised_minutes) AS maximum_minutes,
    SUM(promised_minutes IS NULL) AS missing_values,
    SUM(promised_minutes <= 0) AS invalid_values
FROM orders_raw;

-- delivered_minutes
SELECT
    status,
    COUNT(*) AS total_orders,
    SUM(delivered_minutes IS NULL) AS missing_values,
    SUM(delivered_minutes <= 0) AS invalid_values,
    MIN(delivered_minutes) AS minimum_minutes,
    MAX(delivered_minutes) AS maximum_minutes
FROM orders_raw
GROUP BY status;

-- is_test
SELECT
    is_test,
    COUNT(*) AS total_rows
FROM orders_raw
GROUP BY is_test;

-- Start with against customer_id.
SELECT COUNT(*) AS unmatched_customer_ids
FROM orders_raw
LEFT JOIN customers
    ON orders_raw.customer_id = customers.customer_id
WHERE customers.customer_id IS NULL;

SELECT
    is_test,
    COUNT(*) AS unmatched_orders
FROM orders_raw
LEFT JOIN customers
    ON orders_raw.customer_id = customers.customer_id
WHERE customers.customer_id IS NULL
GROUP BY is_test;

-- Check store_id
SELECT COUNT(*) AS unmatched_store_ids
FROM orders_raw
LEFT JOIN stores
    ON orders_raw.store_id = stores.store_id
WHERE stores.store_id IS NULL;

-- Check rider_id
SELECT COUNT(*) AS unmatched_rider_ids
FROM orders_raw
LEFT JOIN riders
    ON orders_raw.rider_id = riders.rider_id
WHERE riders.rider_id IS NULL;


-- STORES TABLE CLEANING
DESCRIBE stores;
-- Check duplicate and missing store_id values.
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT store_id) AS unique_store_ids,
    SUM(store_id IS NULL) AS missing_store_ids
FROM stores;

-- Check city
SELECT
    city,
    COUNT(*) AS total_stores
FROM stores
GROUP BY city
ORDER BY city;

-- Check night_enabled
SELECT
    night_enabled,
    COUNT(*) AS total_stores
FROM stores
GROUP BY night_enabled;



-- RIDERS TABLE CLEANING
DESCRIBE riders;
-- Check duplicate and missing rider_id values.
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT rider_id) AS unique_rider_ids,
    SUM(rider_id IS NULL) AS missing_rider_ids
FROM riders;

-- Check city
SELECT
    city,
    COUNT(*) AS total_riders
FROM riders
GROUP BY city
ORDER BY city;



-- CUSTOMERS TABLE CHECKING
DESCRIBE customers;
-- Check duplicate and missing customer_id values.
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_id) AS unique_customer_ids,
    SUM(customer_id IS NULL) AS missing_customer_ids
FROM customers;

-- Check city
SELECT
    city,
    COUNT(*) AS total_customers
FROM customers
GROUP BY city
ORDER BY city;

-- Check signup_date
SELECT
    MIN(signup_date) AS earliest_signup,
    MAX(signup_date) AS latest_signup,
    SUM(signup_date IS NULL) AS missing_dates
FROM customers;



-- EXPERIMENT_ASSIGNMENT TABLE CLEANING
DESCRIBE experiment_assignment;
-- Check duplicate and missing customer_id values.
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_id) AS unique_customer_ids,
    SUM(customer_id IS NULL) AS missing_customer_ids
FROM experiment_assignment;

-- Check experiment_group
SELECT
    experiment_group,
    COUNT(*) AS total_customers
FROM experiment_assignment
GROUP BY experiment_group;

-- Check assigned_at
SELECT
    MIN(assigned_at) AS earliest_assignment,
    MAX(assigned_at) AS latest_assignment,
    SUM(assigned_at IS NULL) AS missing_dates
FROM experiment_assignment;

-- Verify customer IDs against customers
SELECT COUNT(*) AS unmatched_customer_ids
FROM experiment_assignment
LEFT JOIN customers
    ON experiment_assignment.customer_id = customers.customer_id
WHERE customers.customer_id IS NULL;



-- COST_RIDER_BY_HOUR TABLE CLEANING
DESCRIBE cost_rider_by_hour;
-- Check hour
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT hour) AS unique_hours,
    MIN(hour) AS minimum_hour,
    MAX(hour) AS maximum_hour,
    SUM(hour IS NULL) AS missing_hours
FROM cost_rider_by_hour;

-- Check rider_cost_per_order
SELECT
    MIN(rider_cost_per_order) AS minimum_cost,
    MAX(rider_cost_per_order) AS maximum_cost,
    SUM(rider_cost_per_order IS NULL) AS missing_costs,
    SUM(rider_cost_per_order < 0) AS negative_costs
FROM cost_rider_by_hour;



-- COST SHEET DATA CLEANING
SELECT * FROM cost_sheet;
-- Check gross_margin_on_goods
SELECT
    gross_margin_on_goods,
    gross_margin_on_goods IS NULL AS is_missing,
    gross_margin_on_goods < 0
        OR gross_margin_on_goods > 1 AS invalid_value
FROM cost_sheet;

-- Check packaging_cost_per_order
SELECT
    packaging_cost_per_order,
    packaging_cost_per_order IS NULL AS is_missing,
    packaging_cost_per_order < 0 AS invalid_value
FROM cost_sheet;

-- night_store_cost_per_store_per_night_inr
SELECT
    night_store_cost_per_store_per_night_inr,
    night_store_cost_per_store_per_night_inr IS NULL AS is_missing,
    night_store_cost_per_store_per_night_inr < 0 AS invalid_value
FROM cost_sheet;



-- M2
-- Timestamp standardisation
SELECT
    source_system,
    COUNT(*) AS total_orders,
    SUM(created_at LIKE '%Z') AS utc_rows,
    SUM(created_at NOT LIKE '%Z') AS non_utc_rows
FROM orders_raw
GROUP BY source_system;

-- Verify timestamp conversion
SELECT
    COUNT(*) AS total_rows,
    SUM(created_at_ist IS NULL) AS missing_timestamps,
    MIN(created_at_ist) AS earliest_timestamp,
    MAX(created_at_ist) AS latest_timestamp
FROM orders_timestamp_clean;
-- orders_timestamp_clean
SELECT
    status,
    is_test,
    COUNT(*) AS total_orders
FROM orders_timestamp_clean
GROUP BY status, is_test
ORDER BY status, is_test;

-- Count eligible delivered orders since launch
SELECT
    COUNT(*) AS eligible_delivered_orders
FROM orders_timestamp_clean
WHERE status = 'DELIVERED'
  AND is_test = 0
  AND created_at_ist >= '2026-09-28 00:00:00';
  
  -- Calculate revenue and variable costs
  SELECT
    orders_timestamp_clean.city,
    CASE
        WHEN HOUR(created_at_ist) BETWEEN 0 AND 3
            THEN 'Night (00-03)'
        WHEN HOUR(created_at_ist) BETWEEN 4 AND 5
            THEN 'Early Morning (04-05)'
        WHEN HOUR(created_at_ist) BETWEEN 6 AND 21
            THEN 'Day (06-21)'
        ELSE 'Late Evening (22-23)'
    END AS hour_band,

    COUNT(*) AS total_orders,
    SUM(gmv) AS total_gmv,
    SUM(discount) AS total_discount,

    SUM((gmv - discount) * 0.22 + delivery_fee)
        AS net_revenue,

    SUM(cost_rider_by_hour.rider_cost_per_order)
        AS total_rider_cost,

    COUNT(*) * 7 AS total_packaging_cost,

    SUM((gmv - discount) * 0.22 + delivery_fee)
      - SUM(cost_rider_by_hour.rider_cost_per_order)
      - COUNT(*) * 7 AS contribution_before_store_cost

FROM orders_timestamp_clean
JOIN cost_rider_by_hour
    ON HOUR(orders_timestamp_clean.created_at_ist)
       = cost_rider_by_hour.hour

WHERE status = 'DELIVERED'
  AND is_test = 0
  AND created_at_ist >= '2026-09-28 00:00:00'

GROUP BY
    orders_timestamp_clean.city,
    hour_band

ORDER BY
    orders_timestamp_clean.city,
    MIN(HOUR(created_at_ist));
    
-- Calculate fixed night-store costs
SELECT
    city,
    COUNT(*) AS total_stores,
    SUM(night_enabled = 1) AS night_enabled_stores,
    SUM(night_enabled = 1) * 56 AS store_nights,
    SUM(night_enabled = 1) * 56 * 2300 AS total_night_store_cost
FROM stores
GROUP BY city
ORDER BY city;

-- Calculate final contribution after store costs
WITH contribution AS (
    SELECT
        orders_timestamp_clean.city,
        CASE
            WHEN HOUR(created_at_ist) BETWEEN 0 AND 3
                THEN 'Night (00-03)'
            WHEN HOUR(created_at_ist) BETWEEN 4 AND 5
                THEN 'Early Morning (04-05)'
            WHEN HOUR(created_at_ist) BETWEEN 6 AND 21
                THEN 'Day (06-21)'
            ELSE 'Late Evening (22-23)'
        END AS hour_band,
        COUNT(*) AS total_orders,
        SUM(gmv) AS total_gmv,
        SUM(discount) AS total_discount,
        SUM((gmv - discount) * 0.22 + delivery_fee) AS net_revenue,
        SUM(cost_rider_by_hour.rider_cost_per_order) AS total_rider_cost,
        COUNT(*) * 7 AS total_packaging_cost,
        SUM((gmv - discount) * 0.22 + delivery_fee)
            - SUM(cost_rider_by_hour.rider_cost_per_order)
            - COUNT(*) * 7 AS contribution_before_store_cost
    FROM orders_timestamp_clean
    JOIN cost_rider_by_hour
        ON HOUR(created_at_ist) = cost_rider_by_hour.hour
    WHERE status = 'DELIVERED'
      AND is_test = 0
      AND created_at_ist >= '2026-09-28 00:00:00'
    GROUP BY orders_timestamp_clean.city, hour_band
),
store_cost AS (
    SELECT
        city,
        SUM(night_enabled = 1) * 56 * 2300 AS fixed_night_cost
    FROM stores
    GROUP BY city
)
SELECT
    contribution.city,
    contribution.hour_band,
    contribution.total_orders,
    contribution.contribution_before_store_cost,
    CASE
        WHEN contribution.hour_band = 'Night (00-03)'
            THEN store_cost.fixed_night_cost
        ELSE 0
    END AS fixed_store_cost,
    contribution.contribution_before_store_cost
        - CASE
            WHEN contribution.hour_band = 'Night (00-03)'
                THEN store_cost.fixed_night_cost
            ELSE 0
          END AS final_contribution,
    ROUND(
        (
            contribution.contribution_before_store_cost
            - CASE
                WHEN contribution.hour_band = 'Night (00-03)'
                    THEN store_cost.fixed_night_cost
                ELSE 0
              END
        ) / contribution.total_orders, 2
    ) AS contribution_per_order
FROM contribution
JOIN store_cost
    ON contribution.city = store_cost.city
ORDER BY contribution.city, contribution.hour_band;

