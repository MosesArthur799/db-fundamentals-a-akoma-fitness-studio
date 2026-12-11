-- =============================================================================
-- Akoma Fitness Studio — Business Questions & Rule Tests (03_queries.sql)
-- "Today" is 2025-02-28 and "last month" is February 2025 (BUSINESS_QUESTIONS.md).
-- Run after 01_schema.sql and 02_seed.sql:
--   psql -U postgres -d akoma_fitness -f sql/03_queries.sql
-- =============================================================================

-- Q1: For every February session, how many bookings it had against its capacity, as a percentage.
-- LEFT JOIN keeps sessions with no bookings (they show 0 booked and 0.0%).
SELECT
    cs.session_id,
    c.name       AS class_name,
    t.full_name  AS trainer,
    cs.starts_at,
    COUNT(b.booking_id) AS booked,
    cs.capacity,
    ROUND(COUNT(b.booking_id) * 100.0 / cs.capacity, 1) AS fill_pct
FROM class_session cs
JOIN class c   ON c.class_id = cs.class_id
JOIN trainer t ON t.trainer_id = cs.trainer_id
LEFT JOIN booking b
       ON b.session_id = cs.session_id
      AND b.status = 'CONFIRMED'
WHERE cs.starts_at >= '2025-02-01'
  AND cs.starts_at <  '2025-03-01'
GROUP BY cs.session_id, c.name, t.full_name, cs.starts_at, cs.capacity
ORDER BY cs.starts_at;

-- Q2: Trainers ranked by the number of confirmed bookings in their February sessions.
SELECT
    RANK() OVER (ORDER BY COUNT(b.booking_id) DESC) AS trainer_rank,
    t.full_name AS trainer,
    COUNT(DISTINCT cs.session_id) AS february_sessions,
    COUNT(b.booking_id)           AS february_bookings
FROM trainer t
LEFT JOIN class_session cs
       ON cs.trainer_id = t.trainer_id
      AND cs.starts_at >= '2025-02-01'
      AND cs.starts_at <  '2025-03-01'
LEFT JOIN booking b
       ON b.session_id = cs.session_id
      AND b.status = 'CONFIRMED'
GROUP BY t.trainer_id, t.full_name
ORDER BY february_bookings DESC;

-- Q3: Members with no confirmed booking in the 30 days up to 2025-02-28 (2025-01-29 to 2025-02-28).
-- NOT EXISTS also returns members who have never booked at all.
SELECT m.member_id, m.full_name, m.email, m.phone
FROM member m
WHERE NOT EXISTS (
    SELECT 1
    FROM booking b
    JOIN class_session cs ON cs.session_id = b.session_id
    WHERE b.member_id = m.member_id
      AND b.status = 'CONFIRMED'
      AND cs.starts_at >= '2025-01-29'
      AND cs.starts_at <  '2025-03-01'
)
ORDER BY m.full_name;

-- Q4: Every booking Kwame Owusu made, with the class, the time, and the plan he was on that day.
-- Imported bookings have no booked_at, so the class date is used instead (MODEL.md A8).
SELECT
    b.booking_id,
    c.name       AS class_name,
    cs.starts_at AS class_time,
    p.code       AS plan_at_booking,
    pp.price_ghs AS plan_price_ghs
FROM booking b
JOIN member m         ON m.member_id = b.member_id
JOIN class_session cs ON cs.session_id = b.session_id
JOIN class c          ON c.class_id = cs.class_id
LEFT JOIN membership ms
       ON ms.member_id = b.member_id
      AND ms.start_date <= COALESCE(b.booked_at::date, cs.starts_at::date)
      AND (ms.end_date IS NULL OR COALESCE(b.booked_at::date, cs.starts_at::date) < ms.end_date)
LEFT JOIN plan p ON p.plan_id = ms.plan_id
LEFT JOIN plan_price pp
       ON pp.plan_id = ms.plan_id
      AND pp.valid_from <= COALESCE(b.booked_at::date, cs.starts_at::date)
      AND (pp.valid_to IS NULL OR COALESCE(b.booked_at::date, cs.starts_at::date) < pp.valid_to)
WHERE m.email = 'kwame.o@example.com'
ORDER BY cs.starts_at;

-- Q5: Which plan Yaa Boateng was on, on 2025-02-01.
SELECT
    m.full_name,
    p.code        AS plan_on_2025_02_01,
    ms.start_date AS plan_start,
    ms.end_date   AS plan_end
FROM member m
JOIN membership ms ON ms.member_id = m.member_id
JOIN plan p        ON p.plan_id = ms.plan_id
WHERE m.email = 'yaa.b@example.com'
  AND ms.start_date <= '2025-02-01'
  AND (ms.end_date IS NULL OR '2025-02-01' < ms.end_date);

-- =============================================================================
-- RULE TESTS
-- Each statement below breaks a rule, so each one MUST end with an ERROR.
-- ON_ERROR_STOP off lets the script carry on after each expected error.
-- =============================================================================
\set ON_ERROR_STOP off

\echo '=== (a) MUST FAIL: a 9th booking (seat 9) in the full Strength class on 2025-02-07 ==='
INSERT INTO booking (member_id, session_id, capacity, seat_no) VALUES (4, 6, 8, 9);

\echo '=== (b) MUST FAIL: taking seat 3, which is already taken in that class ==='
INSERT INTO booking (member_id, session_id, capacity, seat_no) VALUES (10, 6, 8, 3);

\echo '=== (c) MUST FAIL: pretending that class has capacity 9 (foreign key) ==='
INSERT INTO booking (member_id, session_id, capacity, seat_no) VALUES (4, 6, 9, 9);

\echo '=== (d) MUST FAIL: Kwame booking the 2025-02-04 Pilates class a second time (CSV row 95) ==='
INSERT INTO booking (member_id, session_id, capacity, seat_no) VALUES (2, 3, 8, 6);

\echo '=== (e) MUST FAIL: a member email in capital letters ==='
INSERT INTO member (full_name, email, phone) VALUES ('Test Upper', 'UPPER.TEST@example.com', '0240000000');

\echo '=== (f) MUST FAIL: shrinking Strength to 5 seats while 8 seats are taken ==='
UPDATE class SET capacity = 5 WHERE name = 'Strength';

\set ON_ERROR_STOP on

\echo '=== CHECK: nothing above was saved. Expected: 8 | f | 1 | 0 | 8 ==='
SELECT
    (SELECT COUNT(*) FROM booking WHERE session_id = 6 AND status = 'CONFIRMED') AS strength_bookings,
    EXISTS (SELECT 1 FROM booking WHERE session_id = 6 AND seat_no = 9)          AS seat_9_exists,
    (SELECT COUNT(*) FROM booking WHERE member_id = 2 AND session_id = 3)        AS kwame_pilates_bookings,
    (SELECT COUNT(*) FROM member WHERE email <> lower(email))                    AS uppercase_emails,
    (SELECT capacity FROM class WHERE name = 'Strength')                         AS strength_capacity;

\echo '=== MUST WORK: cancelling a booking frees its seat for someone else (undone with ROLLBACK) ==='
BEGIN;
UPDATE booking SET status = 'CANCELLED', seat_no = NULL WHERE booking_id = 88;
INSERT INTO booking (member_id, session_id, capacity, seat_no) VALUES (4, 6, 8, 3);
SELECT booking_id, member_id, seat_no, status
FROM booking
WHERE session_id = 6 AND (booking_id = 88 OR seat_no = 3);
ROLLBACK;
