-- =============================================================================
-- Akoma Fitness Studio — Seed Data (02_seed.sql)
-- Imports ONLY records present in data/plans.csv, data/plan_changes.csv,
-- and data/class_bookings.csv (skipping booking 94 overflow and row 95 dup).
-- =============================================================================

BEGIN;

-- 1. STAFF (MODEL.md A9)
INSERT INTO staff (staff_id, full_name, role) VALUES
    (1, 'Esi',   'FRONT_DESK'),
    (2, 'Owner', 'OWNER');

-- 2. MEMBER (11 distinct members from data/class_bookings.csv)
INSERT INTO member (member_id, full_name, email, phone) VALUES
    ( 1, 'Ama Darko',     'ama.d@example.com',    '0244332211'),
    ( 2, 'Kwame Owusu',   'kwame.o@example.com',  '0201234567'),
    ( 3, 'Akosua Mensah', 'akosua.m@example.com', '0244000111'),
    ( 4, 'Esi Quaye',     'esi.q@example.com',    '0244880007'),
    ( 5, 'Yaw Antwi',     'yaw.a@example.com',    '0208765432'),
    ( 6, 'Efua Sarpong',  'efua.s@example.com',   '0246677889'),
    ( 7, 'Nana Asante',   'nana.a@example.com',   '0277001122'),
    ( 8, 'Yaa Boateng',   'yaa.b@example.com',    '0209988776'),
    ( 9, 'Kofi Adjei',    'kofi.a@example.com',   '0559911223'),
    (10, 'Kojo Anane',    'kojo.a@example.com',   '0201110002'),
    (11, 'Abena Osei',    'abena.o@example.com',  '0209990003');

-- 3. MEMBER_NOTE (exact notes from data/class_bookings.csv)
INSERT INTO member_note (note_id, member_id, note_text) VALUES
    (1, 3, 'Knee injury, avoid high-impact moves'),
    (2, 4, 'Asthma, keep inhaler nearby'),
    (3, 5, 'Wants to lose 5 kg'),
    (4, 7, 'Pregnant, cleared by doctor for gentle classes'),
    (5, 8, 'Training for a 10k in April'),
    (6, 9, 'Prefers morning classes');

-- 4. PLAN (from data/plans.csv)
INSERT INTO plan (plan_id, code, billing_unit) VALUES
    (1, 'MONTHLY',       'per month'),
    (2, 'CLASS_PACK',    'per 10 classes'),
    (3, 'PAY_AS_YOU_GO', 'per class');

-- 5. PLAN_PRICE (MODEL.md A6: initial prices valid from 2025-01-01, staff_id NULL)
INSERT INTO plan_price (plan_price_id, plan_id, price_ghs, valid_from, valid_to, staff_id) VALUES
    (1, 1, 200.00, DATE '2025-01-01', NULL, NULL),
    (2, 2, 180.00, DATE '2025-01-01', NULL, NULL),
    (3, 3,  25.00, DATE '2025-01-01', NULL, NULL);

-- 6. MEMBERSHIP (MODEL.md A5 & A7: half-open [start_date, end_date), 14 rows)
-- Plan IDs: 1 = MONTHLY, 2 = CLASS_PACK, 3 = PAY_AS_YOU_GO
-- Staff IDs: 1 = Esi (FRONT_DESK), 2 = Owner (OWNER)
INSERT INTO membership (membership_id, member_id, plan_id, start_date, end_date, staff_id) VALUES
    -- Ama Darko
    ( 1,  1, 1, DATE '2025-01-01', NULL,              NULL),
    -- Kwame Owusu: PAY_AS_YOU_GO -> MONTHLY on 2025-02-10 by Esi
    ( 2,  2, 3, DATE '2025-01-01', DATE '2025-02-10', NULL),
    ( 3,  2, 1, DATE '2025-02-10', NULL,              1),
    -- Akosua Mensah: CLASS_PACK -> MONTHLY on 2025-01-25 by Esi
    ( 4,  3, 2, DATE '2025-01-01', DATE '2025-01-25', NULL),
    ( 5,  3, 1, DATE '2025-01-25', NULL,              1),
    -- Esi Quaye
    ( 6,  4, 2, DATE '2025-01-01', NULL,              NULL),
    -- Yaw Antwi
    ( 7,  5, 2, DATE '2025-01-01', NULL,              NULL),
    -- Efua Sarpong
    ( 8,  6, 1, DATE '2025-01-01', NULL,              NULL),
    -- Nana Asante
    ( 9,  7, 3, DATE '2025-01-01', NULL,              NULL),
    -- Yaa Boateng: MONTHLY -> CLASS_PACK on 2025-02-14 by Owner
    (10,  8, 1, DATE '2025-01-01', DATE '2025-02-14', NULL),
    (11,  8, 2, DATE '2025-02-14', NULL,              2),
    -- Kofi Adjei
    (12,  9, 2, DATE '2025-01-01', NULL,              NULL),
    -- Kojo Anane
    (13, 10, 3, DATE '2025-01-01', NULL,              NULL),
    -- Abena Osei
    (14, 11, 1, DATE '2025-01-01', NULL,              NULL);

-- 7. TRAINER (from data/class_bookings.csv)
INSERT INTO trainer (trainer_id, full_name) VALUES
    (1, 'Daniel K.'),
    (2, 'Comfort A.'),
    (3, 'Priscilla O.');

-- 8. CLASS (from data/class_bookings.csv)
INSERT INTO class (class_id, name, capacity) VALUES
    (1, 'HIIT',     10),
    (2, 'Pilates',   8),
    (3, 'Yoga',     12),
    (4, 'Spin',     10),
    (5, 'Strength',  8);

-- 9. ROOM (no rows: data/*.csv contains no room assignments)

-- 10. CLASS_SESSION (exact 20 sessions from data/class_bookings.csv, room_id NULL per A11)
INSERT INTO class_session (session_id, class_id, capacity, trainer_id, room_id, starts_at, delivery_mode, meeting_url) VALUES
    ( 1, 3, 12, 2, NULL, TIMESTAMP '2025-01-20 07:00:00', 'IN_PERSON', NULL), -- Yoga (Comfort A.)
    ( 2, 1, 10, 1, NULL, TIMESTAMP '2025-02-03 07:00:00', 'IN_PERSON', NULL), -- HIIT (Daniel K.)
    ( 3, 2,  8, 2, NULL, TIMESTAMP '2025-02-04 12:00:00', 'IN_PERSON', NULL), -- Pilates (Comfort A.)
    ( 4, 3, 12, 2, NULL, TIMESTAMP '2025-02-05 18:00:00', 'IN_PERSON', NULL), -- Yoga (Comfort A.)
    ( 5, 4, 10, 1, NULL, TIMESTAMP '2025-02-06 07:00:00', 'IN_PERSON', NULL), -- Spin (Daniel K.)
    ( 6, 5,  8, 3, NULL, TIMESTAMP '2025-02-07 12:00:00', 'IN_PERSON', NULL), -- Strength (Priscilla O.)
    ( 7, 3, 12, 2, NULL, TIMESTAMP '2025-02-10 12:00:00', 'IN_PERSON', NULL), -- Yoga (Comfort A.)
    ( 8, 4, 10, 1, NULL, TIMESTAMP '2025-02-11 18:00:00', 'IN_PERSON', NULL), -- Spin (Daniel K.)
    ( 9, 5,  8, 3, NULL, TIMESTAMP '2025-02-12 07:00:00', 'IN_PERSON', NULL), -- Strength (Priscilla O.)
    (10, 1, 10, 1, NULL, TIMESTAMP '2025-02-13 12:00:00', 'IN_PERSON', NULL), -- HIIT (Daniel K.)
    (11, 2,  8, 2, NULL, TIMESTAMP '2025-02-14 18:00:00', 'IN_PERSON', NULL), -- Pilates (Comfort A.)
    (12, 5,  8, 3, NULL, TIMESTAMP '2025-02-17 18:00:00', 'IN_PERSON', NULL), -- Strength (Priscilla O.)
    (13, 1, 10, 1, NULL, TIMESTAMP '2025-02-18 07:00:00', 'IN_PERSON', NULL), -- HIIT (Daniel K.)
    (14, 2,  8, 2, NULL, TIMESTAMP '2025-02-19 12:00:00', 'IN_PERSON', NULL), -- Pilates (Comfort A.)
    (15, 3, 12, 2, NULL, TIMESTAMP '2025-02-20 18:00:00', 'IN_PERSON', NULL), -- Yoga (Comfort A.)
    (16, 4, 10, 1, NULL, TIMESTAMP '2025-02-21 07:00:00', 'IN_PERSON', NULL), -- Spin (Daniel K.)
    (17, 2,  8, 2, NULL, TIMESTAMP '2025-02-24 07:00:00', 'IN_PERSON', NULL), -- Pilates (Comfort A.)
    (18, 3, 12, 2, NULL, TIMESTAMP '2025-02-25 12:00:00', 'IN_PERSON', NULL), -- Yoga (Comfort A.)
    (19, 4, 10, 1, NULL, TIMESTAMP '2025-02-26 18:00:00', 'IN_PERSON', NULL), -- Spin (Daniel K.)
    (20, 5,  8, 3, NULL, TIMESTAMP '2025-02-27 07:00:00', 'IN_PERSON', NULL); -- Strength (Priscilla O.)

-- 11. BOOKING (93 valid CSV bookings; skips booking 94 overflow and row 95 duplicate; booked_at NULL per A8)
INSERT INTO booking (booking_id, member_id, session_id, capacity, seat_no, status, booked_at) VALUES
    ( 1,  1,  2, 10,  1, 'CONFIRMED', NULL),
    ( 2,  2,  2, 10,  2, 'CONFIRMED', NULL),
    ( 3,  3,  2, 10,  3, 'CONFIRMED', NULL),
    ( 4,  4,  2, 10,  4, 'CONFIRMED', NULL),
    ( 5,  5,  2, 10,  5, 'CONFIRMED', NULL),
    ( 6,  2,  3,  8,  1, 'CONFIRMED', NULL),
    ( 7,  1,  3,  8,  2, 'CONFIRMED', NULL),
    ( 8,  3,  3,  8,  3, 'CONFIRMED', NULL),
    ( 9,  6,  3,  8,  4, 'CONFIRMED', NULL),
    (10,  5,  3,  8,  5, 'CONFIRMED', NULL),
    (11,  4,  4, 12,  1, 'CONFIRMED', NULL),
    (12,  2,  4, 12,  2, 'CONFIRMED', NULL),
    (13,  1,  4, 12,  3, 'CONFIRMED', NULL),
    (14,  5,  4, 12,  4, 'CONFIRMED', NULL),
    (15,  7,  4, 12,  5, 'CONFIRMED', NULL),
    (16,  3,  4, 12,  6, 'CONFIRMED', NULL),
    (17,  8,  4, 12,  7, 'CONFIRMED', NULL),
    (18,  9,  4, 12,  8, 'CONFIRMED', NULL),
    (19,  6,  4, 12,  9, 'CONFIRMED', NULL),
    (20,  7,  5, 10,  1, 'CONFIRMED', NULL),
    (21,  3,  5, 10,  2, 'CONFIRMED', NULL),
    (22,  6,  5, 10,  3, 'CONFIRMED', NULL),
    (23,  5,  5, 10,  4, 'CONFIRMED', NULL),
    (24,  1,  5, 10,  5, 'CONFIRMED', NULL),
    (25,  9,  7, 12,  1, 'CONFIRMED', NULL),
    (26,  2,  7, 12,  2, 'CONFIRMED', NULL),
    (27,  5,  7, 12,  3, 'CONFIRMED', NULL),
    (28,  6,  7, 12,  4, 'CONFIRMED', NULL),
    (29,  3,  7, 12,  5, 'CONFIRMED', NULL),
    (30,  8,  8, 10,  1, 'CONFIRMED', NULL),
    (31,  7,  8, 10,  2, 'CONFIRMED', NULL),
    (32,  5,  9,  8,  1, 'CONFIRMED', NULL),
    (33,  6,  9,  8,  2, 'CONFIRMED', NULL),
    (34,  8, 10, 10,  1, 'CONFIRMED', NULL),
    (35,  7, 10, 10,  2, 'CONFIRMED', NULL),
    (36,  6, 10, 10,  3, 'CONFIRMED', NULL),
    (37,  9, 10, 10,  4, 'CONFIRMED', NULL),
    (38,  1, 10, 10,  5, 'CONFIRMED', NULL),
    (39,  1, 11,  8,  1, 'CONFIRMED', NULL),
    (40,  2, 11,  8,  2, 'CONFIRMED', NULL),
    (41,  4, 11,  8,  3, 'CONFIRMED', NULL),
    (42,  7, 11,  8,  4, 'CONFIRMED', NULL),
    (43,  6, 11,  8,  5, 'CONFIRMED', NULL),
    (44,  3, 12,  8,  1, 'CONFIRMED', NULL),
    (45,  7, 12,  8,  2, 'CONFIRMED', NULL),
    (46,  1, 12,  8,  3, 'CONFIRMED', NULL),
    (47,  6, 12,  8,  4, 'CONFIRMED', NULL),
    (48,  2, 12,  8,  5, 'CONFIRMED', NULL),
    (49,  9, 13, 10,  1, 'CONFIRMED', NULL),
    (50,  6, 13, 10,  2, 'CONFIRMED', NULL),
    (51,  2, 13, 10,  3, 'CONFIRMED', NULL),
    (52,  8, 13, 10,  4, 'CONFIRMED', NULL),
    (53,  6, 14,  8,  1, 'CONFIRMED', NULL),
    (54,  7, 14,  8,  2, 'CONFIRMED', NULL),
    (55,  3, 14,  8,  3, 'CONFIRMED', NULL),
    (56,  4, 14,  8,  4, 'CONFIRMED', NULL),
    (57,  6, 15, 12,  1, 'CONFIRMED', NULL),
    (58,  4, 15, 12,  2, 'CONFIRMED', NULL),
    (59,  5, 15, 12,  3, 'CONFIRMED', NULL),
    (60,  7, 15, 12,  4, 'CONFIRMED', NULL),
    (61,  3, 16, 10,  1, 'CONFIRMED', NULL),
    (62,  7, 16, 10,  2, 'CONFIRMED', NULL),
    (63,  5, 16, 10,  3, 'CONFIRMED', NULL),
    (64,  4, 17,  8,  1, 'CONFIRMED', NULL),
    (65,  8, 17,  8,  2, 'CONFIRMED', NULL),
    (66,  6, 17,  8,  3, 'CONFIRMED', NULL),
    (67,  9, 17,  8,  4, 'CONFIRMED', NULL),
    (68,  5, 17,  8,  5, 'CONFIRMED', NULL),
    (69,  2, 17,  8,  6, 'CONFIRMED', NULL),
    (70,  3, 18, 12,  1, 'CONFIRMED', NULL),
    (71,  1, 18, 12,  2, 'CONFIRMED', NULL),
    (72,  7, 18, 12,  3, 'CONFIRMED', NULL),
    (73,  4, 18, 12,  4, 'CONFIRMED', NULL),
    (74,  2, 18, 12,  5, 'CONFIRMED', NULL),
    (75,  6, 18, 12,  6, 'CONFIRMED', NULL),
    (76,  9, 19, 10,  1, 'CONFIRMED', NULL),
    (77,  8, 19, 10,  2, 'CONFIRMED', NULL),
    (78,  7, 19, 10,  3, 'CONFIRMED', NULL),
    (79,  8, 20,  8,  1, 'CONFIRMED', NULL),
    (80,  6, 20,  8,  2, 'CONFIRMED', NULL),
    (81,  5, 20,  8,  3, 'CONFIRMED', NULL),
    (82,  3, 20,  8,  4, 'CONFIRMED', NULL),
    (83,  7, 20,  8,  5, 'CONFIRMED', NULL),
    (84, 10,  1, 12,  1, 'CONFIRMED', NULL),
    (85, 11,  1, 12,  2, 'CONFIRMED', NULL),
    (86,  3,  6,  8,  1, 'CONFIRMED', NULL),
    (87,  2,  6,  8,  2, 'CONFIRMED', NULL),
    (88,  8,  6,  8,  3, 'CONFIRMED', NULL),
    (89,  9,  6,  8,  4, 'CONFIRMED', NULL),
    (90,  6,  6,  8,  5, 'CONFIRMED', NULL),
    (91,  7,  6,  8,  6, 'CONFIRMED', NULL),
    (92,  1,  6,  8,  7, 'CONFIRMED', NULL),
    (93,  5,  6,  8,  8, 'CONFIRMED', NULL);

-- 12. AUDIT_LOG (no rows: legacy CSVs record no audited change)

-- Sync every identity sequence after explicit ID inserts
SELECT setval(pg_get_serial_sequence('staff',         'staff_id'),      COALESCE(MAX(staff_id), 1),      MAX(staff_id) IS NOT NULL)      FROM staff;
SELECT setval(pg_get_serial_sequence('member',        'member_id'),     COALESCE(MAX(member_id), 1),     MAX(member_id) IS NOT NULL)     FROM member;
SELECT setval(pg_get_serial_sequence('member_note',   'note_id'),       COALESCE(MAX(note_id), 1),       MAX(note_id) IS NOT NULL)       FROM member_note;
SELECT setval(pg_get_serial_sequence('plan',          'plan_id'),       COALESCE(MAX(plan_id), 1),       MAX(plan_id) IS NOT NULL)       FROM plan;
SELECT setval(pg_get_serial_sequence('plan_price',    'plan_price_id'), COALESCE(MAX(plan_price_id), 1), MAX(plan_price_id) IS NOT NULL) FROM plan_price;
SELECT setval(pg_get_serial_sequence('membership',    'membership_id'), COALESCE(MAX(membership_id), 1), MAX(membership_id) IS NOT NULL) FROM membership;
SELECT setval(pg_get_serial_sequence('trainer',       'trainer_id'),    COALESCE(MAX(trainer_id), 1),    MAX(trainer_id) IS NOT NULL)    FROM trainer;
SELECT setval(pg_get_serial_sequence('class',         'class_id'),      COALESCE(MAX(class_id), 1),      MAX(class_id) IS NOT NULL)      FROM class;
SELECT setval(pg_get_serial_sequence('room',          'room_id'),       COALESCE(MAX(room_id), 1),       MAX(room_id) IS NOT NULL)       FROM room;
SELECT setval(pg_get_serial_sequence('class_session', 'session_id'),    COALESCE(MAX(session_id), 1),    MAX(session_id) IS NOT NULL)    FROM class_session;
SELECT setval(pg_get_serial_sequence('booking',       'booking_id'),    COALESCE(MAX(booking_id), 1),    MAX(booking_id) IS NOT NULL)    FROM booking;
SELECT setval(pg_get_serial_sequence('audit_log',     'audit_id'),      COALESCE(MAX(audit_id), 1),      MAX(audit_id) IS NOT NULL)      FROM audit_log;

COMMIT;
