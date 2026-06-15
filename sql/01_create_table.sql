-- =====================================================================
-- 01_create_table.sql
-- Creates the analytical fact table from the raw ETL load.
--
-- Prerequisite: orders_raw must exist (loaded by python/etl.py).
-- =====================================================================

DROP TABLE IF EXISTS fact_orders CASCADE;

CREATE TABLE fact_orders AS
SELECT
    order_id,
    order_date::date              AS order_date,
    shipping_date::date           AS shipping_date,
    order_region,
    order_country,
    category_name,
    sales::numeric(10,2)          AS sales,
    order_item_quantity           AS quantity,
    benefit_per_order::numeric(10,2) AS profit,
    delivery_delay_days,
    was_late,
    EXTRACT(YEAR  FROM order_date::date) AS order_year,
    EXTRACT(MONTH FROM order_date::date) AS order_month
FROM orders_raw;

-- Indexes on the columns most commonly used as filters / join keys.
CREATE INDEX idx_fact_orders_date    ON fact_orders(order_date);
CREATE INDEX idx_fact_orders_region  ON fact_orders(order_region);

-- Quick sanity check (should print row count to client).
SELECT COUNT(*) AS rows_in_fact_orders FROM fact_orders;
