-- =============================================================================
-- Akoma Fitness Studio — Business Questions & Constraint Proof (03_queries.sql)
-- Reference date ("today"): 2025-02-28 | "Last month": February 2025
-- =============================================================================

-- Q1: How full was each class last month?
-- Note: Uses a LEFT JOIN filtered to active/attended bookings so unbooked February sessions appear at 0.0%.
SELECT
    cs.session_id,
    ct.name AS class_name,
    i.full_name AS trainer,
    cs.delivery_mode,
    cs.starts_at AT TIME ZONE 'UTC' AS session_start_utc,
    COUNT(b.booking_id) AS booked_count,
    cs.capacity,
    ROUND((COUNT(b.booking_id)::NUMERIC / cs.capacity) * 100, 1) AS fill_pct
FROM class_session cs
JOIN class_type ct ON ct.class_type_id = cs.class_type_id
JOIN instructor i  ON i.instructor_id = cs.instructor_id
LEFT JOIN booking b
       ON b.session_id = cs.session_id
      AND b.status IN ('BOOKED', 'ATTENDED')
WHERE cs.starts_at >= TIMESTAMPTZ '2025-02-01 00:00:00+00'
  AND cs.starts_at <  TIMESTAMPTZ '2025-03-01 00:00:00+00'
GROUP BY cs.session_id, ct.name, i.full_name, cs.delivery_mode, cs.starts_at, cs.capacity
ORDER BY cs.starts_at;

-- Q2: Which trainers are the most booked?
-- Note: Ranks all trainers by active/attended bookings across February 2025 sessions using LEFT JOINs.
SELECT
    RANK() OVER (ORDER BY COUNT(b.booking_id) DESC) AS trainer_rank,
    i.instructor_id,
    i.full_name AS trainer,
    i.specialty,
    COUNT(DISTINCT cs.session_id) AS february_sessions,
    COUNT(b.booking_id) AS total_february_bookings
FROM instructor i
LEFT JOIN class_session cs
       ON cs.instructor_id = i.instructor_id
      AND cs.starts_at >= TIMESTAMPTZ '2025-02-01 00:00:00+00'
      AND cs.starts_at <  TIMESTAMPTZ '2025-03-01 00:00:00+00'
LEFT JOIN booking b
       ON b.session_id = cs.session_id
      AND b.status IN ('BOOKED', 'ATTENDED')
GROUP BY i.instructor_id, i.full_name, i.specialty
ORDER BY total_february_bookings DESC, i.full_name;

-- Q3: Which members have quietly stopped coming?
-- Note: Evaluates "last 30 days" against reference date 2025-02-28, including members who have never booked.
SELECT
    m.member_id,
    m.full_name,
    m.email,
    m.phone,
    MAX(cs.starts_at) AT TIME ZONE 'UTC' AS last_class_utc,
    CASE
        WHEN MAX(cs.starts_at) IS NULL THEN NULL
        ELSE EXTRACT(DAY FROM (TIMESTAMPTZ '2025-02-28 23:59:59+00' - MAX(cs.starts_at)))::INT
    END AS days_since_last_class
FROM member m
LEFT JOIN booking b
       ON b.member_id = m.member_id
      AND b.status IN ('BOOKED', 'ATTENDED')
LEFT JOIN class_session cs
       ON cs.session_id = b.session_id
GROUP BY m.member_id, m.full_name, m.email, m.phone
HAVING MAX(cs.starts_at) IS NULL
    OR MAX(cs.starts_at) < (TIMESTAMPTZ '2025-02-28 00:00:00+00' - INTERVAL '30 days')
ORDER BY last_class_utc NULLS FIRST, m.full_name;

-- Q4: A member's booking history, for a disputed charge (Kwame Owusu).
-- Note: Joins temporal membership and plan_price intervals on booking date to reconstruct the exact plan and price at booking time.
SELECT
    b.booking_id,
    m.full_name AS member_name,
    ct.name AS class_name,
    i.full_name AS trainer,
    cs.starts_at AT TIME ZONE 'UTC' AS class_time_utc,
    b.booked_at AT TIME ZONE 'UTC' AS booked_at_utc,
    b.seat_no,
    b.status AS booking_status,
    p.name AS plan_at_booking,
    pp.price AS plan_price_ghs
FROM booking b
JOIN member m         ON m.member_id = b.member_id
JOIN class_session cs ON cs.session_id = b.session_id
JOIN class_type ct    ON ct.class_type_id = cs.class_type_id
JOIN instructor i     ON i.instructor_id = cs.instructor_id
LEFT JOIN membership ms
       ON ms.member_id = m.member_id
      AND (b.booked_at AT TIME ZONE 'UTC')::DATE >= ms.start_date
      AND (ms.end_date IS NULL OR (b.booked_at AT TIME ZONE 'UTC')::DATE <= ms.end_date)
LEFT JOIN plan p      ON p.plan_id = ms.plan_id
LEFT JOIN plan_price pp
       ON pp.plan_id = p.plan_id
      AND (b.booked_at AT TIME ZONE 'UTC')::DATE >= pp.valid_from
      AND (pp.valid_to IS NULL OR (b.booked_at AT TIME ZONE 'UTC')::DATE < pp.valid_to)
WHERE m.email = 'kwame.o@example.com'
ORDER BY cs.starts_at;

-- Q5: Which plan was a member on, on a given date? (Example: Yaa Boateng on 2025-02-01)
-- Note: Evaluates membership start/end bounds against the target date to return point-in-time plan coverage.
SELECT
    m.member_id,
    m.full_name,
    m.email,
    DATE '2025-02-01' AS queried_date,
    p.name AS active_plan_on_date,
    pp.price AS plan_price_ghs,
    ms.start_date AS plan_start_date,
    ms.end_date AS plan_end_date
FROM member m
JOIN membership ms
  ON ms.member_id = m.member_id
 AND DATE '2025-02-01' >= ms.start_date
 AND (ms.end_date IS NULL OR DATE '2025-02-01' <= ms.end_date)
JOIN plan p ON p.plan_id = ms.plan_id
LEFT JOIN plan_price pp
  ON pp.plan_id = p.plan_id
 AND DATE '2025-02-01' >= pp.valid_from
 AND (pp.valid_to IS NULL OR DATE '2025-02-01' < pp.valid_to)
WHERE m.email = 'yaa.b@example.com';

-- Rule Proof: Verify PostgreSQL refuses a 9th booking on Session 6 (2025-02-07 Strength, capacity 8)
-- Note: Attempts to insert Esi Quaye (member_id 4) into seat 9 and catches the trigger exception.
DO $$
BEGIN
    INSERT INTO booking (member_id, session_id, seat_no, status, booked_by, booked_at)
    VALUES (4, 6, 9, 'BOOKED', 2, TIMESTAMPTZ '2025-02-06 10:40:00+00');
    RAISE EXCEPTION 'ERROR: Overbooking should have been blocked!';
EXCEPTION
    WHEN raise_exception THEN
        RAISE NOTICE 'Overbooking blocked as expected: %', SQLERRM;
END $$;