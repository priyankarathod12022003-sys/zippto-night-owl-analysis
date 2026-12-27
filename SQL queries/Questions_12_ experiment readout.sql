-- M3
-- Q1
SELECT
    COUNT(DISTINCT order_id) AS total_delivered_orders
FROM orders_timestamp_clean
WHERE status = 'DELIVERED'
  AND is_test = 0;
  
  -- Q2
  DESCRIBE refund_orders;
-- Verify refund records
SELECT
    COUNT(*) AS total_refund_rows,
    SUM(gmv) AS total_refund_gmv,
    COUNT(DISTINCT order_id) AS unique_refund_orders
FROM refund_orders
WHERE is_test = 0
  AND created_at_ist >= '2026-09-28 00:00:00';
-- Final calculation: Net GMV by city
WITH delivered_city AS (
    SELECT
        city,
        SUM(gmv) AS gross_gmv
    FROM orders_timestamp_clean
    WHERE status = 'DELIVERED'
      AND is_test = 0
      AND created_at_ist >= '2026-09-28 00:00:00'
    GROUP BY city
),
refund_city AS (
    SELECT
        city,
        SUM(ABS(gmv)) AS refunded_gmv
    FROM refund_orders
    WHERE is_test = 0
      AND created_at_ist >= '2026-09-28 00:00:00'
    GROUP BY city
),
city_net_gmv AS (
    SELECT
        delivered_city.city,
        delivered_city.gross_gmv,
        COALESCE(refund_city.refunded_gmv, 0) AS refunded_gmv,
        delivered_city.gross_gmv
            - COALESCE(refund_city.refunded_gmv, 0) AS net_gmv
    FROM delivered_city
    LEFT JOIN refund_city
        ON delivered_city.city = refund_city.city
)
SELECT
    city,
    ROUND(gross_gmv, 2) AS gross_gmv,
    ROUND(refunded_gmv, 2) AS refunded_gmv,
    ROUND(net_gmv, 2) AS net_gmv,
    RANK() OVER (ORDER BY net_gmv DESC) AS city_rank
FROM city_net_gmv
ORDER BY city_rank;

-- Q3
SELECT
    COUNT(*) AS total_orders,
    SUM(
        CASE
            WHEN HOUR(created_at_ist) BETWEEN 0 AND 3
            THEN 1
            ELSE 0
        END
    ) AS night_orders,
    ROUND(
        SUM(
            CASE
                WHEN HOUR(created_at_ist) BETWEEN 0 AND 3
                THEN 1
                ELSE 0
            END
        ) * 100.0 / COUNT(*),
        2
    ) AS night_order_share_percent
FROM orders_timestamp_clean
WHERE status = 'DELIVERED'
  AND is_test = 0
  AND created_at_ist >= '2026-09-28 00:00:00';
  
  -- Q4
  SELECT
    CASE
        WHEN HOUR(created_at_ist) BETWEEN 0 AND 3
            THEN 'Night'
        ELSE 'Day'
    END AS order_period,
    COUNT(*) AS total_orders,
    ROUND(SUM(gmv), 2) AS total_gmv,
    ROUND(AVG(gmv), 2) AS average_order_value
FROM orders_timestamp_clean
WHERE status = 'DELIVERED'
  AND is_test = 0
  AND created_at_ist >= '2026-09-28 00:00:00'
GROUP BY order_period
ORDER BY order_period;

-- Q5
SELECT
    CASE
        WHEN HOUR(created_at_ist) BETWEEN 0 AND 3
            THEN 'Night'
        ELSE 'Day'
    END AS order_period,
    COUNT(*) AS total_orders,
    SUM(
        CASE
            WHEN delivered_minutes <= promised_minutes
                THEN 1
            ELSE 0
        END
    ) AS on_time_orders,
    ROUND(
        SUM(
            CASE
                WHEN delivered_minutes <= promised_minutes
                    THEN 1
                ELSE 0
            END
        ) * 100.0 / COUNT(*),
        2
    ) AS on_time_percentage
FROM orders_timestamp_clean
WHERE status = 'DELIVERED'
  AND is_test = 0
  AND created_at_ist >= '2026-09-28 00:00:00'
GROUP BY order_period
ORDER BY order_period;

-- Q6
WITH order_costs AS (
    SELECT
        CASE
            WHEN HOUR(orders_timestamp_clean.created_at_ist)
                 BETWEEN 0 AND 3
                THEN 'Night'
            ELSE 'Day'
        END AS order_period,
        COUNT(*) AS total_orders,
        SUM((gmv - discount) * 0.22 + delivery_fee) AS net_revenue,
        SUM(cost_rider_by_hour.rider_cost_per_order) AS rider_cost,
        COUNT(*) * 7 AS packaging_cost
    FROM orders_timestamp_clean
    JOIN cost_rider_by_hour
        ON HOUR(orders_timestamp_clean.created_at_ist)
           = cost_rider_by_hour.hour
    WHERE status = 'DELIVERED'
      AND is_test = 0
      AND created_at_ist >= '2026-09-28 00:00:00'
    GROUP BY order_period
),
night_store_cost AS (
    SELECT
        SUM(night_enabled = 1) * 56 * 2300 AS total_store_cost
    FROM stores
)
SELECT
    order_costs.order_period,
    order_costs.total_orders,
    ROUND(order_costs.net_revenue, 2) AS net_revenue,
    ROUND(order_costs.rider_cost, 2) AS rider_cost,
    order_costs.packaging_cost,
    CASE
        WHEN order_costs.order_period = 'Night'
            THEN night_store_cost.total_store_cost
        ELSE 0
    END AS fixed_store_cost,
    ROUND(
        order_costs.net_revenue
        - order_costs.rider_cost
        - order_costs.packaging_cost
        - CASE
            WHEN order_costs.order_period = 'Night'
                THEN night_store_cost.total_store_cost
            ELSE 0
          END,
        2
    ) AS total_contribution,
    ROUND(
        (
            order_costs.net_revenue
            - order_costs.rider_cost
            - order_costs.packaging_cost
            - CASE
                WHEN order_costs.order_period = 'Night'
                    THEN night_store_cost.total_store_cost
                ELSE 0
              END
        ) / order_costs.total_orders,
        2
    ) AS contribution_per_order
FROM order_costs
CROSS JOIN night_store_cost
ORDER BY order_costs.order_period;

-- Q7
WITH night_city AS (
    SELECT
        orders_timestamp_clean.city,
        COUNT(*) AS night_orders,
        SUM((gmv - discount) * 0.22 + delivery_fee) AS net_revenue,
        SUM(cost_rider_by_hour.rider_cost_per_order) AS rider_cost,
        COUNT(*) * 7 AS packaging_cost
    FROM orders_timestamp_clean
    JOIN cost_rider_by_hour
        ON HOUR(orders_timestamp_clean.created_at_ist)
           = cost_rider_by_hour.hour
    WHERE status = 'DELIVERED'
      AND is_test = 0
      AND created_at_ist >= '2026-09-28 00:00:00'
      AND HOUR(created_at_ist) BETWEEN 0 AND 3
    GROUP BY orders_timestamp_clean.city
),
city_store_cost AS (
    SELECT
        city,
        SUM(night_enabled = 1) * 56 * 2300 AS fixed_store_cost
    FROM stores
    GROUP BY city
)
SELECT
    night_city.city,
    night_city.night_orders,
    ROUND(night_city.net_revenue, 2) AS net_revenue,
    ROUND(night_city.rider_cost, 2) AS rider_cost,
    night_city.packaging_cost,
    city_store_cost.fixed_store_cost,
    ROUND(
        night_city.net_revenue
        - night_city.rider_cost
        - night_city.packaging_cost
        - city_store_cost.fixed_store_cost,
        2
    ) AS final_contribution,
    ROUND(
        (
            night_city.net_revenue
            - night_city.rider_cost
            - night_city.packaging_cost
            - city_store_cost.fixed_store_cost
        ) / night_city.night_orders,
        2
    ) AS contribution_per_night_order
FROM night_city
JOIN city_store_cost
    ON night_city.city = city_store_cost.city
ORDER BY contribution_per_night_order ASC;

-- Q8
WITH customer_night_orders AS (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id) AS night_order_count
    FROM orders_timestamp_clean
    WHERE status = 'DELIVERED'
      AND is_test = 0
      AND created_at_ist >= '2026-09-28 00:00:00'
      AND HOUR(created_at_ist) BETWEEN 0 AND 3
    GROUP BY customer_id
)
SELECT
    COUNT(*) AS customers_with_night_orders,
    SUM(
        CASE
            WHEN night_order_count >= 2 THEN 1
            ELSE 0
        END
    ) AS repeat_night_customers,
    ROUND(
        SUM(
            CASE
                WHEN night_order_count >= 2 THEN 1
                ELSE 0
            END
        ) * 100.0 / COUNT(*),
        2
    ) AS night_repeat_rate_percent
FROM customer_night_orders;

-- Q9
-- Calculate refund rate by matching refund IDs with delivered orders.
WITH delivered_orders AS (
    SELECT
        order_id,
        city,
        created_at_ist,
        gmv
    FROM orders_timestamp_clean
    WHERE status = 'DELIVERED'
      AND is_test = 0
      AND created_at_ist >= '2026-09-28 00:00:00'
),
refund_by_order AS (
    SELECT
        order_id,
        SUM(ABS(gmv)) AS refunded_gmv
    FROM refund_orders
    WHERE is_test = 0
    GROUP BY order_id
)
SELECT
    CASE
        WHEN HOUR(delivered_orders.created_at_ist) BETWEEN 0 AND 3
            THEN 'Night'
        ELSE 'Day'
    END AS order_period,
    ROUND(SUM(delivered_orders.gmv), 2) AS gross_gmv,
    ROUND(SUM(COALESCE(refund_by_order.refunded_gmv, 0)), 2)
        AS refunded_gmv,
    ROUND(
        SUM(COALESCE(refund_by_order.refunded_gmv, 0))
        * 100.0 / SUM(delivered_orders.gmv),
        2
    ) AS refund_rate_percent
FROM delivered_orders
LEFT JOIN refund_by_order
    ON delivered_orders.order_id = refund_by_order.order_id
GROUP BY order_period
ORDER BY order_period;

-- Check how many refund order IDs match delivered order IDs.
SELECT
    COUNT(DISTINCT refund_orders.order_id) AS total_refund_orders,
    COUNT(DISTINCT delivered_orders.order_id) AS matched_order_ids
FROM refund_orders
LEFT JOIN orders_timestamp_clean AS delivered_orders
    ON refund_orders.order_id = delivered_orders.order_id
    AND delivered_orders.status = 'DELIVERED'
    AND delivered_orders.is_test = 0
    AND delivered_orders.created_at_ist >= '2026-09-28 00:00:00'
WHERE refund_orders.is_test = 0
  AND refund_orders.created_at_ist >= '2026-09-28 00:00:00';

-- Calculate refund count and refunded GMV by refund-record time (Day/Night).
SELECT
    CASE
        WHEN HOUR(created_at_ist) BETWEEN 0 AND 3 THEN 'Night'
        ELSE 'Day'
    END AS refund_period,
    COUNT(*) AS refund_orders,
    ROUND(SUM(ABS(gmv)), 2) AS refunded_gmv
FROM refund_orders
WHERE is_test = 0
  AND created_at_ist >= '2026-09-28 00:00:00'
GROUP BY refund_period
ORDER BY refund_period;

-- Calculate provisional refund percentages (1.66% Day, 3.71% Night).
SELECT
    'Day' AS period,
    ROUND(1378884.67 * 100 / 83063651.18, 2) AS refund_percentage
UNION ALL
SELECT
    'Night',
    ROUND(517112.52 * 100 / 13940154.26, 2);
    
-- Q10
SELECT
    (SELECT COUNT(*) FROM orders_raw) AS raw_rows,
    (SELECT COUNT(*) FROM orders_dedup) AS cleaned_rows,
    (SELECT COUNT(*) FROM orders_raw)
    - (SELECT COUNT(*) FROM orders_dedup) AS duplicate_rows_removed;
    
-- Q11
SELECT
    source_system,
    COUNT(*) AS total_rows,
    SUM(
        CASE
            WHEN created_at LIKE '%Z' THEN 1
            ELSE 0
        END
    ) AS utc_timestamp_rows
FROM orders_raw
GROUP BY source_system;

-- Q12
-- Check experiment group sizes
SELECT
    experiment_group,
    COUNT(DISTINCT customer_id) AS assigned_users
FROM experiment_assignment
GROUP BY experiment_group;

-- Count night orders by experiment group
SELECT
    experiment_assignment.experiment_group,
    COUNT(orders_timestamp_clean.order_id) AS total_night_orders
FROM experiment_assignment
LEFT JOIN orders_timestamp_clean
    ON experiment_assignment.customer_id =
       orders_timestamp_clean.customer_id
       AND orders_timestamp_clean.status = 'DELIVERED'
       AND orders_timestamp_clean.is_test = 0
       AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
       AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
GROUP BY experiment_assignment.experiment_group;

-- Calculate night orders per assigned user and percentage lift
SELECT
    experiment_group,
    assigned_users,
    night_orders,
    ROUND(night_orders / assigned_users, 4)
        AS night_orders_per_user
FROM (
    SELECT
        experiment_assignment.experiment_group,
        COUNT(DISTINCT experiment_assignment.customer_id)
            AS assigned_users,
        COUNT(orders_timestamp_clean.order_id) AS night_orders
    FROM experiment_assignment
    LEFT JOIN orders_timestamp_clean
        ON experiment_assignment.customer_id =
           orders_timestamp_clean.customer_id
           AND orders_timestamp_clean.status = 'DELIVERED'
           AND orders_timestamp_clean.is_test = 0
           AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
           AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
    GROUP BY experiment_assignment.experiment_group
) AS experiment_results;

-- Calculate percentage lift
WITH experiment_results AS (
    SELECT
        experiment_assignment.experiment_group,
        COUNT(DISTINCT experiment_assignment.customer_id)
            AS assigned_users,
        COUNT(orders_timestamp_clean.order_id) AS night_orders
    FROM experiment_assignment
    LEFT JOIN orders_timestamp_clean
        ON experiment_assignment.customer_id =
           orders_timestamp_clean.customer_id
           AND orders_timestamp_clean.status = 'DELIVERED'
           AND orders_timestamp_clean.is_test = 0
           AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
           AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
    GROUP BY experiment_assignment.experiment_group
)
SELECT
    ROUND(
        (
            MAX(CASE WHEN experiment_group = 'free_delivery'
                THEN night_orders * 1.0 / assigned_users END)
            -
            MAX(CASE WHEN experiment_group = 'control'
                THEN night_orders * 1.0 / assigned_users END)
        )
        /
        MAX(CASE WHEN experiment_group = 'control'
            THEN night_orders * 1.0 / assigned_users END)
        * 100,
        2
    ) AS percentage_lift
    FROM experiment_results;


-- EXPERIMENT_READOUT
-- Randomisation balance check
SELECT
    experiment_assignment.experiment_group,
    COUNT(*) AS assigned_users,
    SUM(CASE WHEN customers.city = 'Bengaluru' THEN 1 ELSE 0 END) AS bengaluru_users,
    SUM(CASE WHEN customers.city = 'Mumbai' THEN 1 ELSE 0 END) AS mumbai_users,
    SUM(CASE WHEN customers.city = 'Gurugram' THEN 1 ELSE 0 END) AS gurugram_users,
    SUM(CASE WHEN customers.city = 'Hyderabad' THEN 1 ELSE 0 END) AS hyderabad_users
FROM experiment_assignment
JOIN customers
    ON experiment_assignment.customer_id = customers.customer_id
GROUP BY experiment_assignment.experiment_group;

-- What percentage of assigned customers placed at least one night order?
SELECT
    experiment_assignment.experiment_group,
    COUNT(DISTINCT experiment_assignment.customer_id)
        AS assigned_users,
    COUNT(DISTINCT orders_timestamp_clean.customer_id)
        AS converted_customers,
    ROUND(
        COUNT(DISTINCT orders_timestamp_clean.customer_id)
        * 100.0 /
        COUNT(DISTINCT experiment_assignment.customer_id),
        2
    ) AS night_conversion_rate
FROM experiment_assignment
LEFT JOIN orders_timestamp_clean
    ON experiment_assignment.customer_id =
       orders_timestamp_clean.customer_id
       AND orders_timestamp_clean.status = 'DELIVERED'
       AND orders_timestamp_clean.is_test = 0
       AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
       AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
GROUP BY experiment_assignment.experiment_group;

-- Night order frequency
SELECT
    experiment_assignment.experiment_group,
    COUNT(orders_timestamp_clean.order_id) AS total_night_orders,
    COUNT(DISTINCT orders_timestamp_clean.customer_id)
        AS night_customers,
    ROUND(
        COUNT(orders_timestamp_clean.order_id) /
        COUNT(DISTINCT orders_timestamp_clean.customer_id),
        2
    ) AS night_orders_per_customer
FROM experiment_assignment
JOIN orders_timestamp_clean
    ON experiment_assignment.customer_id =
       orders_timestamp_clean.customer_id
WHERE orders_timestamp_clean.status = 'DELIVERED'
  AND orders_timestamp_clean.is_test = 0
  AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
  AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
GROUP BY experiment_assignment.experiment_group;

-- Average Order Value (AOV)
SELECT
    experiment_assignment.experiment_group,
    COUNT(orders_timestamp_clean.order_id) AS total_night_orders,
    ROUND(SUM(orders_timestamp_clean.gmv), 2) AS total_night_gmv,
    ROUND(AVG(orders_timestamp_clean.gmv), 2) AS average_order_value
FROM experiment_assignment
JOIN orders_timestamp_clean
    ON experiment_assignment.customer_id =
       orders_timestamp_clean.customer_id
WHERE orders_timestamp_clean.status = 'DELIVERED'
  AND orders_timestamp_clean.is_test = 0
  AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
  AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
GROUP BY experiment_assignment.experiment_group;

-- Contribution margin by experiment group
WITH experiment_orders AS (
    SELECT
        experiment_assignment.experiment_group,
        orders_timestamp_clean.order_id,
        orders_timestamp_clean.gmv,
        orders_timestamp_clean.discount,
        orders_timestamp_clean.delivery_fee,
        cost_rider_by_hour.rider_cost_per_order
    FROM experiment_assignment
    JOIN orders_timestamp_clean
        ON experiment_assignment.customer_id =
           orders_timestamp_clean.customer_id
    JOIN cost_rider_by_hour
        ON HOUR(orders_timestamp_clean.created_at_ist) =
           cost_rider_by_hour.hour
    WHERE orders_timestamp_clean.status = 'DELIVERED'
      AND orders_timestamp_clean.is_test = 0
      AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
      AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
),
group_contribution AS (
    SELECT
        experiment_group,
        COUNT(*) AS total_orders,
        SUM((gmv - discount) * 0.22 + delivery_fee) AS net_revenue,
        SUM(rider_cost_per_order) AS rider_cost,
        COUNT(*) * 7 AS packaging_cost,
        SUM(
            (gmv - discount) * 0.22 + delivery_fee
            - rider_cost_per_order - 7
        ) AS variable_contribution
    FROM experiment_orders
    GROUP BY experiment_group
),
total_orders AS (
    SELECT SUM(total_orders) AS all_night_orders
    FROM group_contribution
)
SELECT
    group_contribution.experiment_group,
    group_contribution.total_orders,
    ROUND(group_contribution.net_revenue, 2) AS net_revenue,
    ROUND(group_contribution.rider_cost, 2) AS rider_cost,
    ROUND(group_contribution.packaging_cost, 2) AS packaging_cost,
    ROUND(
        group_contribution.total_orders * 2060800.00 /
        total_orders.all_night_orders, 2
    ) AS allocated_store_cost,
    ROUND(
        group_contribution.variable_contribution -
        group_contribution.total_orders * 2060800.00 /
        total_orders.all_night_orders, 2
    ) AS final_contribution,
    ROUND(
        (
            group_contribution.variable_contribution -
            group_contribution.total_orders * 2060800.00 /
            total_orders.all_night_orders
        ) / group_contribution.total_orders, 2
    ) AS contribution_per_order
FROM group_contribution
CROSS JOIN total_orders;

-- Statistical significance
WITH conversion_data AS (
    SELECT
        experiment_assignment.experiment_group,
        COUNT(DISTINCT experiment_assignment.customer_id)
            AS assigned_users,
        COUNT(DISTINCT orders_timestamp_clean.customer_id)
            AS converted_customers
    FROM experiment_assignment
    LEFT JOIN orders_timestamp_clean
        ON experiment_assignment.customer_id =
           orders_timestamp_clean.customer_id
       AND orders_timestamp_clean.status = 'DELIVERED'
       AND orders_timestamp_clean.is_test = 0
       AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
       AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
    GROUP BY experiment_assignment.experiment_group
),
group_rates AS (
    SELECT
        SUM(CASE WHEN experiment_group = 'control'
            THEN assigned_users END) AS control_users,
        SUM(CASE WHEN experiment_group = 'control'
            THEN converted_customers END) AS control_converted,
        SUM(CASE WHEN experiment_group = 'free_delivery'
            THEN assigned_users END) AS free_users,
        SUM(CASE WHEN experiment_group = 'free_delivery'
            THEN converted_customers END) AS free_converted
    FROM conversion_data
)
SELECT
    ROUND(
        POWER(
            control_converted * 1.0 / control_users -
            free_converted * 1.0 / free_users, 2
        )
        /
        (
            ((control_converted + free_converted) * 1.0 /
             (control_users + free_users))
            *
            (1 - (control_converted + free_converted) * 1.0 /
             (control_users + free_users))
            *
            (1.0 / control_users + 1.0 / free_users)
        ),
        4
    ) AS chi_square_statistic
FROM group_rates;

-- Confidence intervals
WITH conversion_data AS (
    SELECT
        experiment_assignment.experiment_group,
        COUNT(DISTINCT experiment_assignment.customer_id)
            AS assigned_users,
        COUNT(DISTINCT orders_timestamp_clean.customer_id)
            AS converted_customers
    FROM experiment_assignment
    LEFT JOIN orders_timestamp_clean
        ON experiment_assignment.customer_id =
           orders_timestamp_clean.customer_id
       AND orders_timestamp_clean.status = 'DELIVERED'
       AND orders_timestamp_clean.is_test = 0
       AND orders_timestamp_clean.created_at_ist >= '2026-09-28 00:00:00'
       AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
    GROUP BY experiment_assignment.experiment_group
),
rates AS (
    SELECT
        MAX(CASE WHEN experiment_group = 'free_delivery'
            THEN converted_customers * 1.0 / assigned_users END)
            AS free_rate,
        MAX(CASE WHEN experiment_group = 'control'
            THEN converted_customers * 1.0 / assigned_users END)
            AS control_rate,
        MAX(CASE WHEN experiment_group = 'free_delivery'
            THEN assigned_users END) AS free_users,
        MAX(CASE WHEN experiment_group = 'control'
            THEN assigned_users END) AS control_users
    FROM conversion_data
)
SELECT
    ROUND((free_rate - control_rate) * 100, 2)
        AS conversion_difference_pp,
    ROUND(
        (
            (free_rate - control_rate)
            - 1.96 * SQRT(
                free_rate * (1 - free_rate) / free_users
                +
                control_rate * (1 - control_rate) / control_users
            )
        ) * 100,
        2
    ) AS lower_95_ci,
    ROUND(
        (
            (free_rate - control_rate)
            + 1.96 * SQRT(
                free_rate * (1 - free_rate) / free_users
                +
                control_rate * (1 - control_rate) / control_users
            )
        ) * 100,
        2
    ) AS upper_95_ci
FROM rates;
    
-- Weekly trends
WITH weeks AS (
    SELECT 202640 AS order_week
    UNION ALL SELECT 202641
    UNION ALL SELECT 202642
    UNION ALL SELECT 202643
    UNION ALL SELECT 202644
    UNION ALL SELECT 202645
    UNION ALL SELECT 202646
    UNION ALL SELECT 202647
)
SELECT
    weeks.order_week,
    experiment_assignment.experiment_group,
    COUNT(orders_timestamp_clean.order_id) AS night_orders,
    COUNT(DISTINCT experiment_assignment.customer_id)
        AS assigned_users,
    ROUND(
        COUNT(orders_timestamp_clean.order_id) * 1.0 /
        COUNT(DISTINCT experiment_assignment.customer_id),
        4
    ) AS night_orders_per_assigned_user
FROM weeks
CROSS JOIN experiment_assignment
LEFT JOIN orders_timestamp_clean
    ON experiment_assignment.customer_id =
       orders_timestamp_clean.customer_id
       AND YEARWEEK(orders_timestamp_clean.created_at_ist, 3)
           = weeks.order_week
       AND orders_timestamp_clean.status = 'DELIVERED'
       AND orders_timestamp_clean.is_test = 0
       AND HOUR(orders_timestamp_clean.created_at_ist) BETWEEN 0 AND 3
GROUP BY
    weeks.order_week,
    experiment_assignment.experiment_group
ORDER BY
    weeks.order_week,
    experiment_assignment.experiment_group;

-- Novelty effect analysis
WITH periods AS (
    SELECT
        'First 4 weeks' AS experiment_period,
        202640 AS start_week,
        202643 AS end_week

    UNION ALL

    SELECT
        'Last 4 weeks',
        202644,
        202647
)

SELECT
    periods.experiment_period,
    experiment_assignment.experiment_group,

    COUNT(DISTINCT experiment_assignment.customer_id)
        AS assigned_users,

    COUNT(orders_timestamp_clean.order_id)
        AS night_orders,

    ROUND(
        COUNT(orders_timestamp_clean.order_id) * 1.0 /
        COUNT(DISTINCT experiment_assignment.customer_id),
        4
    ) AS night_orders_per_assigned_user

FROM periods

CROSS JOIN experiment_assignment

LEFT JOIN orders_timestamp_clean
    ON experiment_assignment.customer_id =
       orders_timestamp_clean.customer_id

    AND orders_timestamp_clean.status = 'DELIVERED'
    AND orders_timestamp_clean.is_test = 0

    AND orders_timestamp_clean.created_at_ist >=
        '2026-09-28 00:00:00'

    AND HOUR(orders_timestamp_clean.created_at_ist)
        BETWEEN 0 AND 3

    AND YEARWEEK(orders_timestamp_clean.created_at_ist, 3)
        BETWEEN periods.start_week AND periods.end_week

GROUP BY
    periods.experiment_period,
    experiment_assignment.experiment_group

ORDER BY
    CASE
        WHEN periods.experiment_period = 'First 4 weeks' THEN 1
        ELSE 2
    END,
    experiment_assignment.experiment_group;