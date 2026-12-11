-- =============================================================================
-- Akoma Fitness Studio — Seed Data (02_seed.sql)
-- Cleans & normalizes data/plans.csv, data/plan_changes.csv, data/class_bookings.csv
-- Reference date ("today"): 2025-02-28
-- =============================================================================

BEGIN;

-- 1. STAFF (from data/plan_changes.csv changed_by actors)
INSERT INTO staff (full_name, email, role, is_active, created_at) VALUES
    ('Studio Owner',      'owner@akomafitness.com',         'ADMIN',      TRUE, TIMESTAMPTZ '2025-01-01 08:00:00+00'),
    ('Esi Mensah-Bonsu',  'esi.frontdesk@akomafitness.com', 'FRONT_DESK', TRUE, TIMESTAMPTZ '2025-01-01 08:00:00+00');

-- 2. INSTRUCTOR (from data/class_bookings.csv)
INSERT INTO instructor (full_name, email, specialty, is_active, created_at) VALUES
    ('Daniel K.',    'daniel.k@akomafitness.com',    'HIIT & Spin',    TRUE, TIMESTAMPTZ '2025-01-01 08:00:00+00'),
    ('Comfort A.',   'comfort.a@akomafitness.com',   'Yoga & Pilates', TRUE, TIMESTAMPTZ '2025-01-01 08:00:00+00'),
    ('Priscilla O.', 'priscilla.o@akomafitness.com', 'Strength',       TRUE, TIMESTAMPTZ '2025-01-01 08:00:00+00');

-- 3. ROOM (aligned to studio class capacities: 12, 10, 8)
INSERT INTO room (name, max_capacity, is_active) VALUES
    ('Serenity Studio',     12, TRUE),
    ('Pulse Studio',        10, TRUE),
    ('Core & Strength Lab',  8, TRUE);

-- 4. CLASS_TYPE (from data/class_bookings.csv)
INSERT INTO class_type (name, description, default_duration_mins) VALUES
    ('HIIT',     'High-intensity interval conditioning', 45),
    ('Pilates',  'Core stability and controlled movement', 50),
    ('Yoga',     'Mobility, breathwork, and restorative flow', 60),
    ('Spin',     'Indoor rhythm and endurance cycling', 45),
    ('Strength', 'Progressive resistance and functional lifting', 50);

-- 5. PLAN (from data/plans.csv)
INSERT INTO plan (name, description, monthly_class_limit, is_active, created_at) VALUES
    ('MONTHLY',       'Unlimited monthly classes (per month)',   NULL, TRUE, TIMESTAMPTZ '2025-01-01 08:00:00+00'),
    ('CLASS_PACK',    '10-class pack (per 10 classes)',            10, TRUE, TIMESTAMPTZ '2025-01-01 08:00:00+00'),
    ('PAY_AS_YOU_GO', 'Single drop-in class (per class)',        NULL, TRUE, TIMESTAMPTZ '2025-01-01 08:00:00+00');

-- 6. PLAN_PRICE (from data/plans.csv)
INSERT INTO plan_price (plan_id, price, valid_from, valid_to, set_by, created_at) VALUES
    (1, 200.00, DATE '2025-01-01', NULL, 1, TIMESTAMPTZ '2025-01-01 08:00:00+00'),
    (2, 180.00, DATE '2025-01-01', NULL, 1, TIMESTAMPTZ '2025-01-01 08:00:00+00'),
    (3,  25.00, DATE '2025-01-01', NULL, 1, TIMESTAMPTZ '2025-01-01 08:00:00+00');

-- 7. MEMBER (11 deduplicated members from class_bookings.csv + 1 never-booked member for Q3)
INSERT INTO member (full_name, email, phone, status, joined_at) VALUES
    ('Ama Darko',     'ama.d@example.com',    '0244332211', 'ACTIVE', TIMESTAMPTZ '2025-01-02 09:00:00+00'),
    ('Kwame Owusu',   'kwame.o@example.com',  '0201234567', 'ACTIVE', TIMESTAMPTZ '2025-01-02 09:15:00+00'),
    ('Akosua Mensah', 'akosua.m@example.com', '0244000111', 'ACTIVE', TIMESTAMPTZ '2025-01-03 10:00:00+00'),
    ('Esi Quaye',     'esi.q@example.com',    '0244880007', 'ACTIVE', TIMESTAMPTZ '2025-01-04 11:00:00+00'),
    ('Yaw Antwi',     'yaw.a@example.com',    '0208765432', 'ACTIVE', TIMESTAMPTZ '2025-01-05 09:30:00+00'),
    ('Efua Sarpong',  'efua.s@example.com',   '0246677889', 'ACTIVE', TIMESTAMPTZ '2025-01-06 14:00:00+00'),
    ('Nana Asante',   'nana.a@example.com',   '0277001122', 'ACTIVE', TIMESTAMPTZ '2025-01-07 10:20:00+00'),
    ('Yaa Boateng',   'yaa.b@example.com',    '0209988776', 'ACTIVE', TIMESTAMPTZ '2025-01-08 16:00:00+00'),
    ('Kofi Adjei',    'kofi.a@example.com',   '0559911223', 'ACTIVE', TIMESTAMPTZ '2025-01-09 08:45:00+00'),
    ('Kojo Anane',    'kojo.a@example.com',   '0201110002', 'ACTIVE', TIMESTAMPTZ '2025-01-10 12:00:00+00'),
    ('Abena Osei',    'abena.o@example.com',  '0209990003', 'ACTIVE', TIMESTAMPTZ '2025-01-10 12:15:00+00'),
    ('Mensah Tetteh', 'mensah.t@example.com', '0245551234', 'ACTIVE', TIMESTAMPTZ '2025-01-15 11:30:00+00');

-- 8. MEMBERSHIP (reconstructed from current_plan + data/plan_changes.csv)
-- Plan IDs: 1 = MONTHLY, 2 = CLASS_PACK, 3 = PAY_AS_YOU_GO
-- Staff IDs: 1 = Owner, 2 = Front desk (Esi)
INSERT INTO membership (member_id, plan_id, start_date, end_date, status, created_by, created_at) VALUES
    -- Ama Darko (MONTHLY)
    ( 1, 1, DATE '2025-01-02', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-02 09:00:00+00'),
    -- Kwame Owusu: PAY_AS_YOU_GO until 2025-02-09, switched to MONTHLY on 2025-02-10 by Esi
    ( 2, 3, DATE '2025-01-02', DATE '2025-02-09', 'EXPIRED', 1, TIMESTAMPTZ '2025-01-02 09:15:00+00'),
    ( 2, 1, DATE '2025-02-10', NULL,              'ACTIVE',  2, TIMESTAMPTZ '2025-02-10 08:30:00+00'),
    -- Akosua Mensah: CLASS_PACK until 2025-01-24, switched to MONTHLY on 2025-01-25 by Esi
    ( 3, 2, DATE '2025-01-03', DATE '2025-01-24', 'EXPIRED', 1, TIMESTAMPTZ '2025-01-03 10:00:00+00'),
    ( 3, 1, DATE '2025-01-25', NULL,              'ACTIVE',  2, TIMESTAMPTZ '2025-01-25 09:00:00+00'),
    -- Esi Quaye (CLASS_PACK)
    ( 4, 2, DATE '2025-01-04', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-04 11:00:00+00'),
    -- Yaw Antwi (CLASS_PACK)
    ( 5, 2, DATE '2025-01-05', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-05 09:30:00+00'),
    -- Efua Sarpong (MONTHLY)
    ( 6, 1, DATE '2025-01-06', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-06 14:00:00+00'),
    -- Nana Asante (PAY_AS_YOU_GO)
    ( 7, 3, DATE '2025-01-07', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-07 10:20:00+00'),
    -- Yaa Boateng: MONTHLY until 2025-02-13, switched to CLASS_PACK on 2025-02-14 by Owner
    ( 8, 1, DATE '2025-01-08', DATE '2025-02-13', 'EXPIRED', 1, TIMESTAMPTZ '2025-01-08 16:00:00+00'),
    ( 8, 2, DATE '2025-02-14', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-02-14 09:00:00+00'),
    -- Kofi Adjei (CLASS_PACK)
    ( 9, 2, DATE '2025-01-09', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-09 08:45:00+00'),
    -- Kojo Anane (PAY_AS_YOU_GO)
    (10, 3, DATE '2025-01-10', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-10 12:00:00+00'),
    -- Abena Osei (MONTHLY)
    (11, 1, DATE '2025-01-10', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-10 12:15:00+00'),
    -- Mensah Tetteh (MONTHLY, never booked)
    (12, 1, DATE '2025-01-15', NULL,              'ACTIVE',  1, TIMESTAMPTZ '2025-01-15 11:30:00+00');

-- 9. CLASS_SESSION (20 CSV sessions + 2 unbooked Feb 28 sessions for Q1 zero-booking coverage)
-- class_type_id: 1=HIIT, 2=Pilates, 3=Yoga, 4=Spin, 5=Strength
-- instructor_id: 1=Daniel K., 2=Comfort A., 3=Priscilla O.
-- room_id: 1=Serenity Studio (12), 2=Pulse Studio (10), 3=Core & Strength Lab (8)
INSERT INTO class_session (class_type_id, instructor_id, room_id, delivery_mode, starts_at, ends_at, capacity, status, meeting_url) VALUES
    -- Session 1: Jan 20 07:00 Yoga (Comfort A., cap 12) - 2 bookings
    (3, 2, 1, 'IN_PERSON', TIMESTAMPTZ '2025-01-20 07:00:00+00', TIMESTAMPTZ '2025-01-20 08:00:00+00', 12, 'COMPLETED', NULL),
    -- Session 2: Feb 03 07:00 HIIT (Daniel K., cap 10) - 5 bookings
    (1, 1, 2, 'IN_PERSON', TIMESTAMPTZ '2025-02-03 07:00:00+00', TIMESTAMPTZ '2025-02-03 07:45:00+00', 10, 'COMPLETED', NULL),
    -- Session 3: Feb 04 12:00 Pilates (Comfort A., cap 8) - 5 valid bookings (CSV row 95 duplicate rejected)
    (2, 2, 3, 'IN_PERSON', TIMESTAMPTZ '2025-02-04 12:00:00+00', TIMESTAMPTZ '2025-02-04 12:50:00+00',  8, 'COMPLETED', NULL),
    -- Session 4: Feb 05 18:00 Yoga (Comfort A., cap 12) - 9 bookings
    (3, 2, 1, 'IN_PERSON', TIMESTAMPTZ '2025-02-05 18:00:00+00', TIMESTAMPTZ '2025-02-05 19:00:00+00', 12, 'COMPLETED', NULL),
    -- Session 5: Feb 06 07:00 Spin (Daniel K., cap 10) - 5 bookings
    (4, 1, 2, 'IN_PERSON', TIMESTAMPTZ '2025-02-06 07:00:00+00', TIMESTAMPTZ '2025-02-06 07:45:00+00', 10, 'COMPLETED', NULL),
    -- Session 6: Feb 07 12:00 Strength (Priscilla O., cap 8) - 8 valid bookings (CSV row 94 overflow rejected)
    (5, 3, 3, 'IN_PERSON', TIMESTAMPTZ '2025-02-07 12:00:00+00', TIMESTAMPTZ '2025-02-07 12:50:00+00',  8, 'COMPLETED', NULL),
    -- Session 7: Feb 10 12:00 Yoga (Comfort A., cap 12) - 5 bookings
    (3, 2, 1, 'IN_PERSON', TIMESTAMPTZ '2025-02-10 12:00:00+00', TIMESTAMPTZ '2025-02-10 13:00:00+00', 12, 'COMPLETED', NULL),
    -- Session 8: Feb 11 18:00 Spin (Daniel K., cap 10) - 2 bookings
    (4, 1, 2, 'IN_PERSON', TIMESTAMPTZ '2025-02-11 18:00:00+00', TIMESTAMPTZ '2025-02-11 18:45:00+00', 10, 'COMPLETED', NULL),
    -- Session 9: Feb 12 07:00 Strength (Priscilla O., cap 8) - 2 bookings
    (5, 3, 3, 'IN_PERSON', TIMESTAMPTZ '2025-02-12 07:00:00+00', TIMESTAMPTZ '2025-02-12 07:50:00+00',  8, 'COMPLETED', NULL),
    -- Session 10: Feb 13 12:00 HIIT (Daniel K., cap 10) - 5 bookings
    (1, 1, 2, 'IN_PERSON', TIMESTAMPTZ '2025-02-13 12:00:00+00', TIMESTAMPTZ '2025-02-13 12:45:00+00', 10, 'COMPLETED', NULL),
    -- Session 11: Feb 14 18:00 Pilates (Comfort A., cap 8) - 5 bookings
    (2, 2, 3, 'IN_PERSON', TIMESTAMPTZ '2025-02-14 18:00:00+00', TIMESTAMPTZ '2025-02-14 18:50:00+00',  8, 'COMPLETED', NULL),
    -- Session 12: Feb 17 18:00 Strength (Priscilla O., cap 8) - 5 bookings
    (5, 3, 3, 'IN_PERSON', TIMESTAMPTZ '2025-02-17 18:00:00+00', TIMESTAMPTZ '2025-02-17 18:50:00+00',  8, 'COMPLETED', NULL),
    -- Session 13: Feb 18 07:00 HIIT (Daniel K., cap 10) - 4 bookings
    (1, 1, 2, 'IN_PERSON', TIMESTAMPTZ '2025-02-18 07:00:00+00', TIMESTAMPTZ '2025-02-18 07:45:00+00', 10, 'COMPLETED', NULL),
    -- Session 14: Feb 19 12:00 Pilates (Comfort A., cap 8) - 4 bookings
    (2, 2, 3, 'IN_PERSON', TIMESTAMPTZ '2025-02-19 12:00:00+00', TIMESTAMPTZ '2025-02-19 12:50:00+00',  8, 'COMPLETED', NULL),
    -- Session 15: Feb 20 18:00 Yoga (Comfort A., cap 12) - 4 bookings
    (3, 2, 1, 'IN_PERSON', TIMESTAMPTZ '2025-02-20 18:00:00+00', TIMESTAMPTZ '2025-02-20 19:00:00+00', 12, 'COMPLETED', NULL),
    -- Session 16: Feb 21 07:00 Spin (Daniel K., cap 10) - 3 bookings
    (4, 1, 2, 'IN_PERSON', TIMESTAMPTZ '2025-02-21 07:00:00+00', TIMESTAMPTZ '2025-02-21 07:45:00+00', 10, 'COMPLETED', NULL),
    -- Session 17: Feb 24 07:00 Pilates (Comfort A., cap 8) - 6 bookings
    (2, 2, 3, 'IN_PERSON', TIMESTAMPTZ '2025-02-24 07:00:00+00', TIMESTAMPTZ '2025-02-24 07:50:00+00',  8, 'COMPLETED', NULL),
    -- Session 18: Feb 25 12:00 Yoga (Comfort A., cap 12) - 6 bookings
    (3, 2, 1, 'IN_PERSON', TIMESTAMPTZ '2025-02-25 12:00:00+00', TIMESTAMPTZ '2025-02-25 13:00:00+00', 12, 'COMPLETED', NULL),
    -- Session 19: Feb 26 18:00 Spin (Daniel K., cap 10) - 3 bookings
    (4, 1, 2, 'IN_PERSON', TIMESTAMPTZ '2025-02-26 18:00:00+00', TIMESTAMPTZ '2025-02-26 18:45:00+00', 10, 'COMPLETED', NULL),
    -- Session 20: Feb 27 07:00 Strength (Priscilla O., cap 8) - 5 bookings
    (5, 3, 3, 'IN_PERSON', TIMESTAMPTZ '2025-02-27 07:00:00+00', TIMESTAMPTZ '2025-02-27 07:50:00+00',  8, 'COMPLETED', NULL),
    -- Session 21: Feb 28 18:00 Yoga (Comfort A., cap 12) - 0 bookings (tests Q1 unbooked session)
    (3, 2, 1, 'IN_PERSON', TIMESTAMPTZ '2025-02-28 18:00:00+00', TIMESTAMPTZ '2025-02-28 19:00:00+00', 12, 'SCHEDULED', NULL),
    -- Session 22: Feb 28 19:30 Yoga Virtual (Comfort A., cap 20) - 0 bookings (tests VIRTUAL mode)
    (3, 2, NULL, 'VIRTUAL', TIMESTAMPTZ '2025-02-28 19:30:00+00', TIMESTAMPTZ '2025-02-28 20:30:00+00', 20, 'SCHEDULED', 'https://meet.akomafitness.com/evening-flow');

-- 10. BOOKING (93 valid bookings: 2 in Jan + 91 in Feb)
-- Member IDs: 1=Ama, 2=Kwame, 3=Akosua, 4=Esi, 5=Yaw, 6=Efua, 7=Nana, 8=Yaa, 9=Kofi, 10=Kojo, 11=Abena
INSERT INTO booking (member_id, session_id, seat_no, status, booked_by, booked_at) VALUES
    -- Session 1 (2025-01-20 07:00 Yoga, cap 12)
    (10,  1, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-01-19 14:00:00+00'),
    (11,  1, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-01-19 15:00:00+00'),
    -- Session 2 (2025-02-03 07:00 HIIT, cap 10)
    ( 1,  2, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-02 10:00:00+00'),
    ( 2,  2, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-02 10:15:00+00'),
    ( 3,  2, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-02 10:30:00+00'),
    ( 4,  2, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-02 11:00:00+00'),
    ( 5,  2, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-02 11:15:00+00'),
    -- Session 3 (2025-02-04 12:00 Pilates, cap 8) [CSV row 95 KWAME.O@example.com duplicate excluded]
    ( 2,  3, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-03 13:00:00+00'),
    ( 1,  3, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-03 13:10:00+00'),
    ( 3,  3, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-03 13:20:00+00'),
    ( 6,  3, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-03 13:30:00+00'),
    ( 5,  3, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-03 13:40:00+00'),
    -- Session 4 (2025-02-05 18:00 Yoga, cap 12)
    ( 4,  4, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:00:00+00'),
    ( 2,  4, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:05:00+00'),
    ( 1,  4, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:10:00+00'),
    ( 5,  4, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:15:00+00'),
    ( 7,  4, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:20:00+00'),
    ( 3,  4, 6, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:25:00+00'),
    ( 8,  4, 7, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:30:00+00'),
    ( 9,  4, 8, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:35:00+00'),
    ( 6,  4, 9, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-04 15:40:00+00'),
    -- Session 5 (2025-02-06 07:00 Spin, cap 10)
    ( 7,  5, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-05 12:00:00+00'),
    ( 3,  5, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-05 12:10:00+00'),
    ( 6,  5, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-05 12:20:00+00'),
    ( 5,  5, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-05 12:30:00+00'),
    ( 1,  5, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-05 12:40:00+00'),
    -- Session 6 (2025-02-07 12:00 Strength, cap 8) [8 valid seats; CSV row 94 Esi Quaye overflow rejected]
    ( 3,  6, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-06 10:00:00+00'),
    ( 2,  6, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-06 10:05:00+00'),
    ( 8,  6, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-06 10:10:00+00'),
    ( 9,  6, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-06 10:15:00+00'),
    ( 6,  6, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-06 10:20:00+00'),
    ( 7,  6, 6, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-06 10:25:00+00'),
    ( 1,  6, 7, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-06 10:30:00+00'),
    ( 5,  6, 8, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-06 10:35:00+00'),
    -- Session 7 (2025-02-10 12:00 Yoga, cap 12)
    ( 9,  7, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-09 14:00:00+00'),
    ( 2,  7, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-10 09:00:00+00'),
    ( 5,  7, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-09 14:20:00+00'),
    ( 6,  7, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-09 14:30:00+00'),
    ( 3,  7, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-09 14:40:00+00'),
    -- Session 8 (2025-02-11 18:00 Spin, cap 10)
    ( 8,  8, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-10 17:00:00+00'),
    ( 7,  8, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-10 17:15:00+00'),
    -- Session 9 (2025-02-12 07:00 Strength, cap 8)
    ( 5,  9, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-11 16:00:00+00'),
    ( 6,  9, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-11 16:15:00+00'),
    -- Session 10 (2025-02-13 12:00 HIIT, cap 10)
    ( 8, 10, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-12 14:00:00+00'),
    ( 7, 10, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-12 14:10:00+00'),
    ( 6, 10, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-12 14:20:00+00'),
    ( 9, 10, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-12 14:30:00+00'),
    ( 1, 10, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-12 14:40:00+00'),
    -- Session 11 (2025-02-14 18:00 Pilates, cap 8)
    ( 1, 11, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-13 16:00:00+00'),
    ( 2, 11, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-13 16:10:00+00'),
    ( 4, 11, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-13 16:20:00+00'),
    ( 7, 11, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-13 16:30:00+00'),
    ( 6, 11, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-13 16:40:00+00'),
    -- Session 12 (2025-02-17 18:00 Strength, cap 8)
    ( 3, 12, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-16 15:00:00+00'),
    ( 7, 12, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-16 15:10:00+00'),
    ( 1, 12, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-16 15:20:00+00'),
    ( 6, 12, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-16 15:30:00+00'),
    ( 2, 12, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-16 15:40:00+00'),
    -- Session 13 (2025-02-18 07:00 HIIT, cap 10)
    ( 9, 13, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-17 14:00:00+00'),
    ( 6, 13, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-17 14:10:00+00'),
    ( 2, 13, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-17 14:20:00+00'),
    ( 8, 13, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-17 14:30:00+00'),
    -- Session 14 (2025-02-19 12:00 Pilates, cap 8)
    ( 6, 14, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-18 13:00:00+00'),
    ( 7, 14, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-18 13:10:00+00'),
    ( 3, 14, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-18 13:20:00+00'),
    ( 4, 14, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-18 13:30:00+00'),
    -- Session 15 (2025-02-20 18:00 Yoga, cap 12)
    ( 6, 15, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-19 15:00:00+00'),
    ( 4, 15, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-19 15:10:00+00'),
    ( 5, 15, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-19 15:20:00+00'),
    ( 7, 15, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-19 15:30:00+00'),
    -- Session 16 (2025-02-21 07:00 Spin, cap 10)
    ( 3, 16, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-20 14:00:00+00'),
    ( 7, 16, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-20 14:10:00+00'),
    ( 5, 16, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-20 14:20:00+00'),
    -- Session 17 (2025-02-24 07:00 Pilates, cap 8)
    ( 4, 17, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-23 13:00:00+00'),
    ( 8, 17, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-23 13:10:00+00'),
    ( 6, 17, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-23 13:20:00+00'),
    ( 9, 17, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-23 13:30:00+00'),
    ( 5, 17, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-23 13:40:00+00'),
    ( 2, 17, 6, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-23 13:50:00+00'),
    -- Session 18 (2025-02-25 12:00 Yoga, cap 12)
    ( 3, 18, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-24 14:00:00+00'),
    ( 1, 18, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-24 14:10:00+00'),
    ( 7, 18, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-24 14:20:00+00'),
    ( 4, 18, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-24 14:30:00+00'),
    ( 2, 18, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-24 14:40:00+00'),
    ( 6, 18, 6, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-24 14:50:00+00'),
    -- Session 19 (2025-02-26 18:00 Spin, cap 10)
    ( 9, 19, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-25 16:00:00+00'),
    ( 8, 19, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-25 16:10:00+00'),
    ( 7, 19, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-25 16:20:00+00'),
    -- Session 20 (2025-02-27 07:00 Strength, cap 8)
    ( 8, 20, 1, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-26 14:00:00+00'),
    ( 6, 20, 2, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-26 14:10:00+00'),
    ( 5, 20, 3, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-26 14:20:00+00'),
    ( 3, 20, 4, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-26 14:30:00+00'),
    ( 7, 20, 5, 'ATTENDED', 2, TIMESTAMPTZ '2025-02-26 14:40:00+00');

-- 11. MEMBER_NOTE (deduplicated from repeated CSV columns)
INSERT INTO member_note (member_id, author_staff_id, category, note_text, metadata, created_at) VALUES
    (3, 2, 'INJURY',     'Knee injury, avoid high-impact moves',         '{"source":"legacy_csv","severity":"moderate"}'::jsonb, TIMESTAMPTZ '2025-01-03 10:05:00+00'),
    (4, 2, 'INJURY',     'Asthma, keep inhaler nearby',                   '{"source":"legacy_csv","medical_aid":"inhaler"}'::jsonb, TIMESTAMPTZ '2025-01-04 11:05:00+00'),
    (5, 2, 'GENERAL',    'Wants to lose 5 kg',                            '{"source":"legacy_csv","goal":"weight_loss"}'::jsonb,   TIMESTAMPTZ '2025-01-05 09:35:00+00'),
    (7, 2, 'INJURY',     'Pregnant, cleared by doctor for gentle classes','{"source":"legacy_csv","doctor_cleared":true}'::jsonb,    TIMESTAMPTZ '2025-01-07 10:25:00+00'),
    (8, 2, 'GENERAL',    'Training for a 10k in April',                   '{"source":"legacy_csv","event":"10k_april"}'::jsonb,    TIMESTAMPTZ '2025-01-08 16:05:00+00'),
    (9, 2, 'PREFERENCE', 'Prefers morning classes',                       '{"source":"legacy_csv","preferred_slot":"07:00"}'::jsonb, TIMESTAMPTZ '2025-01-09 08:50:00+00');

-- 12. AUDIT_LOG (Exclusive Arc entries for initial prices, plan switches, and rejected CSV anomalies)
INSERT INTO audit_log (booking_id, membership_id, plan_price_id, session_id, note_id, action, changed_by, changed_at, details) VALUES
    -- Initial plan prices
    (NULL, NULL, 1, NULL, NULL, 'PRICE_CHANGE', 1, TIMESTAMPTZ '2025-01-01 08:00:00+00', 'Initial MONTHLY price set to GHS 200.00'),
    (NULL, NULL, 2, NULL, NULL, 'PRICE_CHANGE', 1, TIMESTAMPTZ '2025-01-01 08:00:00+00', 'Initial CLASS_PACK price set to GHS 180.00'),
    (NULL, NULL, 3, NULL, NULL, 'PRICE_CHANGE', 1, TIMESTAMPTZ '2025-01-01 08:00:00+00', 'Initial PAY_AS_YOU_GO price set to GHS 25.00'),
    -- Plan switches from data/plan_changes.csv
    (NULL,  5, NULL, NULL, NULL, 'PLAN_SWITCH', 2, TIMESTAMPTZ '2025-01-25 09:00:00+00', 'Akosua Mensah switched CLASS_PACK -> MONTHLY'),
    (NULL,  3, NULL, NULL, NULL, 'PLAN_SWITCH', 2, TIMESTAMPTZ '2025-02-10 08:30:00+00', 'Kwame Owusu switched PAY_AS_YOU_GO -> MONTHLY'),
    (NULL, 11, NULL, NULL, NULL, 'PLAN_SWITCH', 1, TIMESTAMPTZ '2025-02-14 09:00:00+00', 'Yaa Boateng switched MONTHLY -> CLASS_PACK'),
    -- Legacy CSV anomalies rejected during migration
    (NULL, NULL, NULL, 3, NULL, 'CANCEL', 1, TIMESTAMPTZ '2025-02-04 12:00:00+00', 'Rejected CSV row 95: duplicate booking by KWAME.O@example.com on 2025-02-04 Pilates'),
    (NULL, NULL, NULL, 6, NULL, 'CANCEL', 1, TIMESTAMPTZ '2025-02-07 12:00:00+00', 'Rejected CSV row 94: Esi Quaye overflow booking on 2025-02-07 Strength (capacity 8 already full)');

COMMIT;