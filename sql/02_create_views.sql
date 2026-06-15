-- =====================================================================
-- 02_create_views.sql
-- Analytics layer: five business-oriented views over fact_orders.
-- Each view answers one operational question and powers one dashboard
-- element (or the Power Automate alert flow).
--
-- Prerequisite: fact_orders must exist (created by 01_create_table.sql).
-- =====================================================================


-- ---------------------------------------------------------------------
-- VIEW 1: v_regional_kpis
-- Purpose: regional aggregates for executive scorecard.
-- Powers : KPI cards / regional comparison table on the Overview page.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_regional_kpis AS
SELECT
    order_region,
    COUNT(*)                                    AS total_orders,
    SUM(sales)                                  AS total_sales,
    SUM(profit)                                 AS total_profit,
    ROUND(AVG(delivery_delay_days)::numeric, 2) AS avg_delay_days,
    ROUND(100.0 * SUM(was_late) / COUNT(*), 2)  AS late_delivery_pct
FROM fact_orders
GROUP BY order_region
ORDER BY late_delivery_pct DESC;


-- ---------------------------------------------------------------------
-- VIEW 2: v_monthly_trend
-- Purpose: monthly sales vs late-delivery rate.
-- Powers : the dual-axis line/column chart on the Overview page.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_monthly_trend AS
SELECT
    DATE_TRUNC('month', order_date)::date       AS month,
    SUM(sales)                                  AS total_sales,
    SUM(was_late)                               AS late_deliveries,
    COUNT(*)                                    AS total_orders,
    ROUND(100.0 * SUM(was_late) / COUNT(*), 2)  AS late_pct
FROM fact_orders
GROUP BY 1
ORDER BY 1;


-- ---------------------------------------------------------------------
-- VIEW 3: v_worst_orders
-- Purpose: drill-down list of the 100 most-delayed orders.
-- Powers : the operational drill-down table.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_worst_orders AS
SELECT
    order_id,
    order_date,
    order_region,
    category_name,
    sales,
    delivery_delay_days
FROM fact_orders
WHERE was_late = 1
ORDER BY delivery_delay_days DESC
LIMIT 100;


-- ---------------------------------------------------------------------
-- VIEW 4: v_alert_check        (consumed by Power Automate)
-- Purpose: per-region late-delivery rate over the last 7 days of data,
--          plus a boolean flag indicating breach of the 25% threshold.
-- Powers : daily Power Automate flow that emails operations when any
--          region exceeds the threshold.
-- Note   : anchor date uses MAX(order_date) rather than CURRENT_DATE
--          because the DataCo dataset is historical.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_alert_check AS
WITH last_7_days AS (
    SELECT order_region, was_late
    FROM fact_orders
    WHERE order_date >= (
        SELECT MAX(order_date) - INTERVAL '7 days' FROM fact_orders
    )
)
SELECT
    order_region,
    COUNT(*)                                    AS orders_last_7d,
    ROUND(100.0 * SUM(was_late) / COUNT(*), 2)  AS late_pct_last_7d,
    CASE
        WHEN ROUND(100.0 * SUM(was_late) / COUNT(*), 2) > 25
        THEN 1 ELSE 0
    END                                         AS alert_triggered
FROM last_7_days
GROUP BY order_region;


-- ---------------------------------------------------------------------
-- VIEW 5: v_category_ranking
-- Purpose: rank categories by sales AND by lateness in the same query.
-- Powers : "Top 10 Categories" bar chart and category drill-down.
-- Demonstrates: window functions (RANK OVER).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_category_ranking AS
SELECT
    category_name,
    SUM(sales)                                  AS total_sales,
    RANK() OVER (ORDER BY SUM(sales) DESC)      AS sales_rank,
    ROUND(100.0 * SUM(was_late) / COUNT(*), 2)  AS late_pct,
    RANK() OVER (
        ORDER BY 100.0 * SUM(was_late) / COUNT(*) DESC
    )                                           AS lateness_rank
FROM fact_orders
GROUP BY category_name;
