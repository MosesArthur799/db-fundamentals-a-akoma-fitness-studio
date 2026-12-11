-- =============================================================================
-- Akoma Fitness Studio — Business Questions & Constraint Tests (03_queries.sql)
-- Reference date ("today"): 2025-02-28 | "Last month": February 2025
-- =============================================================================

-- Q1: February 2025 session fill percentage for every session, including any with zero bookings.
SELECT
    cs.session_id,
    c.name AS class_name,
    t.full_name AS trainer,
    cs.delivery_mode,
    cs.starts_at,
    COUNT(b.booking_id) AS booked_count,
    cs.capacity,
    ROUND((COUNT(b.booking_id)::NUMERIC / cs.capacity) * 100, 1) AS fill_pct
FROM class_session cs
JOIN class c   ON c.class_id = cs.class_id
JOIN trainer t ON t.trainer_id = cs.trainer_id
LEFT JOIN booking b
       ON b.session_id = cs.session_id
      AND b.status = 'CONFIRMED'
WHERE cs.starts_at >= TIMESTAMP '2025-02-01 00:00:00'
  AND cs.starts_at <  TIMESTAMP '2025-03-01 00:00:00'
GROUP BY cs.session_id, c.name, t.full_name, cs.delivery_mode, cs.starts_at, cs.capacity
ORDER BY cs.starts_at;

-- Q2: Trainers ranked by total confirmed bookings across February 2025 sessions.
SELECT
    RANK() OVER (ORDER BY COUNT(b.booking_id) DESC) AS trainer_rank,
    t.trainer_id,
    t.full_name AS trainer,
    COUNT(DISTINCT cs.session_id) AS february_sessions,
    COUNT(b.booking_id) AS total_february_bookings
FROM trainer t
LEFT JOIN class_session cs
       ON cs.trainer_id = t.trainer_id
      AND cs.starts_at >= TIMESTAMP '2025-02-01 00:00:00'
      AND cs.starts_at <  TIMESTAMP '2025-03-01 00:00:00'
LEFT JOIN booking b
       ON b.session_id = cs.session_id
      AND b.status = 'CONFIRMED'
GROUP BY t.trainer_id, t.full_name
ORDER BY total_february_bookings DESC, t.full_name;

-- Q3: Members with no confirmed booking in the 30-day window ending 2025-02-28 (including never-booked members).
SELECT
    m.member_id,
    m.full_name,
    m.email,
    m.phone,
    (
        SELECT MAX(cs2.starts_at)
        FROM booking b2
        JOIN class_session cs2 ON cs2.session_id = b2.session_id
        WHERE b2.member_id = m.member_id
          AND b2.status = 'CONFIRMED'
    ) AS last_class_at
FROM member m
WHERE NOT EXISTS (
    SELECT 1
    FROM booking b
    JOIN class_session cs ON cs.session_id = b.session_id
    WHERE b.member_id = m.member_id
      AND b.status = 'CONFIRMED'
      AND cs.starts_at >= TIMESTAMP '2025-02-28 00:00:00' - INTERVAL '30 days'
      AND cs.starts_at <  TIMESTAMP '2025-03-01 00:00:00'
)
ORDER BY last_class_at NULLS FIRST, m.full_name;

-- Q4: Kwame Owusu's booking history with the plan and price active on each booking date.
SELECT
    b.booking_id,
    m.full_name AS member_name,
    c.name AS class_name,
    t.full_name AS trainer,
    cs.starts_at AS class_time,
    COALESCE(b.booked_at::date, cs.starts_at::date) AS booking_date,
    b.seat_no,
    b.status AS booking_status,
    p.code AS plan_at_booking,
    pp.price_ghs AS plan_price_ghs
FROM booking b
JOIN member m         ON m.member_id = b.member_id
JOIN class_session cs ON cs.session_id = b.session_id
JOIN class c          ON c.class_id = cs.class_id
JOIN trainer t        ON t.trainer_id = cs.trainer_id
LEFT JOIN membership ms
       ON ms.member_id = m.member_id
      AND ms.start_date <= COALESCE(b.booked_at::date, cs.starts_at::date)
      AND (ms.end_date IS NULL OR COALESCE(b.booked_at::date, cs.starts_at::date) < ms.end_date)
LEFT JOIN plan p      ON p.plan_id = ms.plan_id
LEFT JOIN plan_price pp
       ON pp.plan_id = p.plan_id
      AND pp.valid_from <= COALESCE(b.booked_at::date, cs.starts_at::date)
      AND (pp.valid_to IS NULL OR COALESCE(b.booked_at::date, cs.starts_at::date) < pp.valid_to)
WHERE m.email = 'kwame.o@example.com'
ORDER BY cs.starts_at;

-- Q5: Yaa Boateng's active plan and price on 2025-02-01 using half-open membership and price ranges.
SELECT
    m.member_id,
    m.full_name,
    m.email,
    DATE '2025-02-01' AS queried_date,
    p.code AS active_plan_on_date,
    pp.price_ghs AS plan_price_ghs,
    ms.start_date AS plan_start_date,
    ms.end_date AS plan_end_date
FROM member m
JOIN membership ms
  ON ms.member_id = m.member_id
 AND ms.start_date <= DATE '2025-02-01'
 AND (ms.end_date IS NULL OR DATE '2025-02-01' < ms.end_date)
JOIN plan p ON p.plan_id = ms.plan_id
LEFT JOIN plan_price pp
  ON pp.plan_id = p.plan_id
 AND pp.valid_from <= DATE '2025-02-01'
 AND (pp.valid_to IS NULL OR DATE '2025-02-01' < pp.valid_to)
WHERE m.email = 'yaa.b@example.com';

-- =============================================================================
-- CONSTRAINT TESTS (must-fail statements run with ON_ERROR_STOP off)
-- =============================================================================
\set ON_ERROR_STOP off

\echo '=== (a) MUST FAIL: 9th booking with seat_no 9 in full Strength 2025-02-07 12:00 session ==='
INSERT INTO booking (member_id, session_id, capacity, seat_no, status)
VALUES (4, 6, 8, 9, 'CONFIRMED');

\echo '=== (b) MUST FAIL: Reusing seat 3 in full Strength 2025-02-07 12:00 session ==='
INSERT INTO booking (member_id, session_id, capacity, seat_no, status)
VALUES (10, 6, 8, 3, 'CONFIRMED');

\echo '=== (c) MUST FAIL: Booking claiming capacity 9 for Strength 2025-02-07 12:00 (composite FK) ==='
INSERT INTO booking (member_id, session_id, capacity, seat_no, status)
VALUES (4, 6, 9, 9, 'CONFIRMED');

\echo '=== (d) MUST FAIL: Kwame booking Pilates 2025-02-04 12:00 again ==='
INSERT INTO booking (member_id, session_id, capacity, seat_no, status)
VALUES (2, 3, 8, 6, 'CONFIRMED');

\echo '=== (e) MUST FAIL: Inserting a member with an uppercase email ==='
INSERT INTO member (full_name, email, phone)
VALUES ('Test Uppercase', 'UPPER.TEST@example.com', '0240000000');

\echo '=== (f) MUST FAIL: Lowering Strength capacity to 5 (ON UPDATE CASCADE + CHECK) ==='
UPDATE class SET capacity = 5 WHERE name = 'Strength';

\set ON_ERROR_STOP on

\echo '=== MUST SUCCEED: Cancelling a booking frees the seat for another member (rolled back) ==='
BEGIN;
UPDATE booking
   SET status = 'CANCELLED',
       seat_no = NULL
 WHERE booking_id = 88;

INSERT INTO booking (member_id, session_id, capacity, seat_no, status)
VALUES (4, 6, 8, 3, 'CONFIRMED');

SELECT booking_id, member_id, session_id, capacity, seat_no, status
FROM booking
WHERE session_id = 6 AND (booking_id = 88 OR seat_no = 3)
ORDER BY booking_id;
ROLLBACK;
