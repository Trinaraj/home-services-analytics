-- =====================================================================
-- Home Services Analytics: business questions (PostgreSQL)
-- Synthetic data, January to December 2025. Amounts are in rupees.
--
-- Terms used below
--   Net value        = list price minus discount, on completed bookings only
--   Platform fee     = net value x the category's fee percentage
--   Completion rate  = completed bookings / all bookings
--   Cancel rate      = cancelled bookings / all bookings
--   90-day repeat    = the customer completes at least one other booking
--                      within 90 days of the service date of their first
--                      booking. Defined once, in the customer_retention
--                      view before H8, and used by H8 and H9.
--
-- These queries describe differences between groups. They do not prove
-- what caused them, and the data itself was made by a script.
-- =====================================================================

-- H1. What are the headline numbers for the year?
SELECT COUNT(*)                                                   AS bookings,
       COUNT(*) FILTER (WHERE status = 'Completed')               AS completed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'Completed') / COUNT(*), 1)
                                                                  AS completion_pct,
       ROUND(SUM(b.list_price - b.discount) FILTER (WHERE status = 'Completed'))
                                                                  AS net_value,
       ROUND(AVG(b.list_price - b.discount) FILTER (WHERE status = 'Completed'))
                                                                  AS avg_order_value,
       ROUND(SUM((b.list_price - b.discount) * k.platform_fee_pct / 100)
             FILTER (WHERE status = 'Completed'))                 AS platform_fee,
       ROUND(AVG(rating), 2)                                      AS avg_rating
FROM bookings b
JOIN categories k USING (category_id);


-- H2. How do bookings and value move month by month?
WITH monthly AS (
    SELECT DATE_TRUNC('month', service_date)::date                AS month,
           COUNT(*)                                               AS bookings,
           COUNT(*) FILTER (WHERE status = 'Completed')           AS completed,
           SUM(list_price - discount) FILTER (WHERE status = 'Completed') AS net_value
    FROM bookings
    GROUP BY 1
)
SELECT TO_CHAR(month, 'Mon')                                      AS month,
       bookings,
       ROUND(100.0 * completed / bookings, 1)                     AS completion_pct,
       ROUND(net_value)                                           AS net_value,
       ROUND(100 * (net_value / LAG(net_value) OVER (ORDER BY monthly.month) - 1), 1)
                                                                  AS growth_pct
FROM monthly
ORDER BY monthly.month;


-- H3. How do the cities compare?
SELECT c.city_name,
       COUNT(*)                                                   AS bookings,
       ROUND(SUM(b.list_price - b.discount) FILTER (WHERE status = 'Completed'))
                                                                  AS net_value,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'Completed') / COUNT(*), 1)
                                                                  AS completion_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE cancelled_by = 'Customer') / COUNT(*), 1)
                                                                  AS customer_cancel_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE cancelled_by = 'Provider') / COUNT(*), 1)
                                                                  AS provider_cancel_pct,
       ROUND(AVG(b.rating), 2)                                    AS avg_rating
FROM bookings b
JOIN customers cu USING (customer_id)
JOIN cities c     USING (city_id)
GROUP BY c.city_name
ORDER BY net_value DESC;


-- H4. Which service categories earn the most for the platform?
SELECT k.category_name,
       COUNT(*) FILTER (WHERE status = 'Completed')               AS completed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'Completed') / COUNT(*), 1)
                                                                  AS completion_pct,
       ROUND(SUM(b.list_price - b.discount) FILTER (WHERE status = 'Completed'))
                                                                  AS net_value,
       ROUND(SUM((b.list_price - b.discount) * k.platform_fee_pct / 100)
             FILTER (WHERE status = 'Completed'))                 AS platform_fee,
       ROUND(100 * SUM((b.list_price - b.discount) * k.platform_fee_pct / 100)
                       FILTER (WHERE status = 'Completed')
             / SUM(SUM((b.list_price - b.discount) * k.platform_fee_pct / 100)
                       FILTER (WHERE status = 'Completed')) OVER (), 1)
                                                                  AS fee_share_pct
FROM bookings b
JOIN categories k USING (category_id)
GROUP BY k.category_name
ORDER BY platform_fee DESC;


-- H5. Do cancellation rates differ by the wait between booking and service?
SELECT CASE WHEN service_date - booked_on = 0 THEN '1. Same day'
            WHEN service_date - booked_on <= 2 THEN '2. 1-2 days'
            WHEN service_date - booked_on <= 5 THEN '3. 3-5 days'
            ELSE '4. 6 days or more' END                          AS wait,
       COUNT(*)                                                   AS bookings,
       ROUND(100.0 * COUNT(*) FILTER (WHERE cancelled_by = 'Customer') / COUNT(*), 1)
                                                                  AS customer_cancel_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE cancelled_by = 'Provider') / COUNT(*), 1)
                                                                  AS provider_cancel_pct
FROM bookings
GROUP BY 1
ORDER BY 1;


-- H6. Where and when do service providers cancel most?
--     HAVING drops city-months too small to judge.
SELECT c.city_name,
       TO_CHAR(b.service_date, 'Mon')                             AS month,
       COUNT(*)                                                   AS bookings,
       ROUND(100.0 * COUNT(*) FILTER (WHERE cancelled_by = 'Provider') / COUNT(*), 1)
                                                                  AS provider_cancel_pct
FROM bookings b
JOIN providers p USING (provider_id)
JOIN cities c    USING (city_id)
GROUP BY c.city_name, TO_CHAR(b.service_date, 'Mon')
HAVING COUNT(*) >= 30
ORDER BY provider_cancel_pct DESC
LIMIT 5;


-- H7. Which providers should be reviewed?
--     Ranked inside each city; only providers with 20 or more bookings.
--     The flag uses the cancellation rate itself, so check it against
--     later data before acting on it.
WITH scorecard AS (
    SELECT p.provider_id, c.city_name, k.category_name,
           COUNT(*)                                               AS bookings,
           ROUND(AVG(b.rating), 2)                                AS avg_rating,
           ROUND(100.0 * COUNT(*) FILTER (WHERE cancelled_by = 'Provider') / COUNT(*), 1)
                                                                  AS provider_cancel_pct
    FROM bookings b
    JOIN providers  p ON p.provider_id = b.provider_id
    JOIN cities     c ON c.city_id     = p.city_id
    JOIN categories k ON k.category_id = p.category_id
    GROUP BY p.provider_id, c.city_name, k.category_name
    HAVING COUNT(*) >= 20
)
SELECT provider_id, city_name, category_name, bookings, avg_rating, provider_cancel_pct,
       RANK() OVER (PARTITION BY city_name ORDER BY provider_cancel_pct DESC) AS rank_in_city
FROM scorecard
WHERE avg_rating < 4.2 AND provider_cancel_pct >= 10
ORDER BY provider_cancel_pct DESC, provider_id;


-- H7b. Optional check: does the review flag hold up on later data?
--      Flags providers on January to June only (8 or more bookings), then
--      looks at what the same providers did from July to December.
WITH first_half AS (
    SELECT provider_id,
           COALESCE(AVG(rating) < 4.2, FALSE)
           AND 100.0 * COUNT(*) FILTER (WHERE cancelled_by = 'Provider') / COUNT(*) >= 10
                                                                  AS flagged
    FROM bookings
    WHERE service_date < DATE '2025-07-01'
    GROUP BY provider_id
    HAVING COUNT(*) >= 8
)
SELECT CASE WHEN flagged THEN 'Flagged on Jan-Jun data'
            ELSE 'Not flagged' END                                AS provider_group,
       COUNT(DISTINCT provider_id)                                AS providers,
       COUNT(*)                                                   AS bookings_jul_dec,
       ROUND(100.0 * COUNT(*) FILTER (WHERE cancelled_by = 'Provider') / COUNT(*), 1)
                                                                  AS provider_cancel_pct
FROM bookings
JOIN first_half USING (provider_id)
WHERE service_date >= DATE '2025-07-01'
GROUP BY flagged
ORDER BY flagged DESC;


-- ---------------------------------------------------------------------
-- RETENTION: one definition, used by both H8 and H9.
-- Run this once before H8. It creates a view, which is a saved query.
--
--   First booking = the customer's earliest booking, whatever its outcome
--   Who counts    = customers whose first service date is on or before
--                   2 October 2025, because later customers do not have a
--                   full 90 days inside the data
--   Repeat        = at least one OTHER booking completed within 90 days
--                   of the first service date
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW customer_retention AS
WITH numbered AS (
    SELECT customer_id, booking_id, booked_on, service_date, status, cancelled_by,
           ROW_NUMBER() OVER (PARTITION BY customer_id
                              ORDER BY booked_on, booking_id)     AS booking_no
    FROM bookings
)
SELECT f.customer_id,
       cu.channel,
       f.service_date                                             AS first_service_date,
       CASE WHEN f.status = 'Completed'      THEN 'Completed'
            WHEN f.cancelled_by = 'Customer' THEN 'Customer cancelled'
            ELSE 'Provider cancelled' END                         AS first_outcome,
       CASE WHEN EXISTS (SELECT 1
                         FROM bookings later
                         WHERE later.customer_id  = f.customer_id
                           AND (later.booked_on, later.booking_id) > (f.booked_on, f.booking_id)
                           AND later.service_date >= f.service_date
                           AND later.status       = 'Completed'
                           AND later.service_date <= f.service_date + 90)
            THEN 1 ELSE 0 END                                     AS repeat_90d
FROM numbered f
JOIN customers cu ON cu.customer_id = f.customer_id
WHERE f.booking_no = 1
  AND f.service_date <= DATE '2025-10-02';


-- H8. How does the 90-day repeat rate differ by acquisition channel?
--     ROLLUP adds the total row. AVG of a 0/1 column is a rate.
SELECT COALESCE(channel, 'All customers')                         AS channel,
       COUNT(*)                                                   AS new_customers,
       SUM(repeat_90d)                                            AS repeat_customers,
       ROUND(100.0 * AVG(repeat_90d), 1)                          AS repeat_rate_pct
FROM customer_retention
GROUP BY ROLLUP (channel)
ORDER BY GROUPING(channel), repeat_rate_pct DESC;


-- H9. How does the 90-day repeat rate differ by the outcome of the first
--     booking? Same view, so the total row must match the one in H8.
SELECT COALESCE(first_outcome, 'All customers')                   AS first_booking,
       COUNT(*)                                                   AS new_customers,
       SUM(repeat_90d)                                            AS repeat_customers,
       ROUND(100.0 * AVG(repeat_90d), 1)                          AS repeat_rate_pct
FROM customer_retention
GROUP BY ROLLUP (first_outcome)
ORDER BY GROUPING(first_outcome), repeat_rate_pct DESC;


-- H10. What do discounts cost?
SELECT CASE WHEN discount = 0 THEN '1. None'
            WHEN discount <= 0.15 * list_price THEN '2. About 10%'
            WHEN discount <= 0.25 * list_price THEN '3. About 20%'
            ELSE '4. About 30%' END                               AS discount_band,
       COUNT(*)                                                   AS completed,
       ROUND(AVG(list_price))                                     AS avg_list_price,
       ROUND(AVG(list_price - discount))                          AS avg_order_value,
       ROUND(SUM(discount))                                       AS discount_given
FROM bookings
WHERE status = 'Completed'
GROUP BY 1
ORDER BY 1;
