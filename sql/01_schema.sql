-- =============================================================================
-- Akoma Fitness Studio â€” PostgreSQL 18 Schema (01_schema.sql)
-- Strict 3NF | Temporal Pricing & Memberships | Exclusive Arc Audit Log
-- =============================================================================

BEGIN;

-- 1. STAFF
CREATE TABLE staff (
    staff_id    INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name   VARCHAR(120) NOT NULL,
    email       VARCHAR(255) NOT NULL UNIQUE,
    role        VARCHAR(30)  NOT NULL CHECK (role IN ('ADMIN', 'MANAGER', 'FRONT_DESK')),
    is_active   BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_staff_email_lower CHECK (email = LOWER(email))
);

-- 2. INSTRUCTOR
CREATE TABLE instructor (
    instructor_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name     VARCHAR(120) NOT NULL,
    email         VARCHAR(255) NOT NULL UNIQUE,
    specialty     VARCHAR(100),
    is_active     BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_instructor_email_lower CHECK (email = LOWER(email))
);

-- 3. ROOM
CREATE TABLE room (
    room_id       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name          VARCHAR(80) NOT NULL UNIQUE,
    max_capacity  INT         NOT NULL CHECK (max_capacity > 0),
    is_active     BOOLEAN     NOT NULL DEFAULT TRUE
);

-- 4. CLASS_TYPE
CREATE TABLE class_type (
    class_type_id         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name                  VARCHAR(80)  NOT NULL UNIQUE,
    description           TEXT,
    default_duration_mins INT          NOT NULL CHECK (default_duration_mins > 0)
);

-- 5. PLAN
CREATE TABLE plan (
    plan_id             INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name                VARCHAR(80) NOT NULL UNIQUE,
    description         TEXT,
    monthly_class_limit INT         CHECK (monthly_class_limit IS NULL OR monthly_class_limit > 0),
    is_active           BOOLEAN     NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. PLAN_PRICE
CREATE TABLE plan_price (
    plan_price_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    plan_id       INT            NOT NULL REFERENCES plan(plan_id),
    price         NUMERIC(10, 2) NOT NULL CHECK (price >= 0),
    valid_from    DATE           NOT NULL,
    valid_to      DATE,
    set_by        INT            NOT NULL REFERENCES staff(staff_id),
    created_at    TIMESTAMPTZ    NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_plan_price_dates CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE UNIQUE INDEX uq_plan_price_active
    ON plan_price (plan_id)
    WHERE valid_to IS NULL;

-- 7. MEMBER
CREATE TABLE member (
    member_id   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name   VARCHAR(120) NOT NULL,
    email       VARCHAR(255) NOT NULL UNIQUE,
    phone       VARCHAR(30),
    status      VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE'
                CHECK (status IN ('ACTIVE', 'PAUSED', 'INACTIVE')),
    joined_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_member_email_lower CHECK (email = LOWER(email))
);

-- 8. MEMBERSHIP
CREATE TABLE membership (
    membership_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id     INT         NOT NULL REFERENCES member(member_id),
    plan_id       INT         NOT NULL REFERENCES plan(plan_id),
    start_date    DATE        NOT NULL,
    end_date      DATE,
    status        VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
                  CHECK (status IN ('ACTIVE', 'CANCELLED', 'EXPIRED')),
    created_by    INT         NOT NULL REFERENCES staff(staff_id),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_membership_dates CHECK (end_date IS NULL OR end_date >= start_date)
);

CREATE UNIQUE INDEX uq_membership_active
    ON membership (member_id)
    WHERE end_date IS NULL AND status = 'ACTIVE';

-- 9. CLASS_SESSION
CREATE TABLE class_session (
    session_id    INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    class_type_id INT         NOT NULL REFERENCES class_type(class_type_id),
    instructor_id INT         NOT NULL REFERENCES instructor(instructor_id),
    room_id       INT         REFERENCES room(room_id),
    delivery_mode VARCHAR(20) NOT NULL DEFAULT 'IN_PERSON'
                  CHECK (delivery_mode IN ('IN_PERSON', 'VIRTUAL')),
    starts_at     TIMESTAMPTZ NOT NULL,
    ends_at       TIMESTAMPTZ NOT NULL,
    capacity      INT         NOT NULL CHECK (capacity > 0),
    status        VARCHAR(20) NOT NULL DEFAULT 'SCHEDULED'
                  CHECK (status IN ('SCHEDULED', 'COMPLETED', 'CANCELLED')),
    meeting_url   TEXT,
    CONSTRAINT chk_session_time CHECK (ends_at > starts_at),
    CONSTRAINT chk_session_delivery_room CHECK (
        (delivery_mode = 'IN_PERSON' AND room_id IS NOT NULL) OR
        (delivery_mode = 'VIRTUAL'   AND room_id IS NULL)
    )
);

-- 10. BOOKING
CREATE TABLE booking (
    booking_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id  INT         NOT NULL REFERENCES member(member_id),
    session_id INT         NOT NULL REFERENCES class_session(session_id),
    seat_no    INT         NOT NULL CHECK (seat_no >= 1),
    status     VARCHAR(20) NOT NULL DEFAULT 'BOOKED'
               CHECK (status IN ('BOOKED', 'ATTENDED', 'CANCELLED', 'NO_SHOW')),
    booked_by  INT         NOT NULL REFERENCES staff(staff_id),
    booked_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX uq_booking_active_seat
    ON booking (session_id, seat_no)
    WHERE status IN ('BOOKED', 'ATTENDED');

CREATE UNIQUE INDEX uq_booking_active_member_session
    ON booking (member_id, session_id)
    WHERE status IN ('BOOKED', 'ATTENDED');

-- 11. MEMBER_NOTE
CREATE TABLE member_note (
    note_id         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id       INT         NOT NULL REFERENCES member(member_id),
    author_staff_id INT         NOT NULL REFERENCES staff(staff_id),
    category        VARCHAR(30) NOT NULL DEFAULT 'GENERAL'
                    CHECK (category IN ('GENERAL', 'INJURY', 'PREFERENCE', 'BILLING')),
    note_text       TEXT        NOT NULL CHECK (LENGTH(TRIM(note_text)) > 0),
    metadata        JSONB       NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 12. AUDIT_LOG (Exclusive Arc strict foreign keys)
CREATE TABLE audit_log (
    audit_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    booking_id    INT         REFERENCES booking(booking_id),
    membership_id INT         REFERENCES membership(membership_id),
    plan_price_id INT         REFERENCES plan_price(plan_price_id),
    session_id    INT         REFERENCES class_session(session_id),
    note_id       INT         REFERENCES member_note(note_id),
    action        VARCHAR(20) NOT NULL
                  CHECK (action IN ('INSERT', 'UPDATE', 'CANCEL', 'PRICE_CHANGE', 'PLAN_SWITCH')),
    changed_by    INT         NOT NULL REFERENCES staff(staff_id),
    changed_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    details       TEXT,
    CONSTRAINT chk_audit_single_target CHECK (
        num_nonnulls(booking_id, membership_id, plan_price_id, session_id, note_id) = 1
    )
);

-- =============================================================================
-- INTEGRITY TRIGGERS
-- =============================================================================

CREATE OR REPLACE FUNCTION fn_enforce_booking_capacity()
RETURNS TRIGGER AS $$
DECLARE
    v_capacity INT;
    v_status   VARCHAR(20);
BEGIN
    SELECT capacity, status
      INTO v_capacity, v_status
      FROM class_session
     WHERE session_id = NEW.session_id;

    IF v_status = 'CANCELLED' AND NEW.status IN ('BOOKED', 'ATTENDED') THEN
        RAISE EXCEPTION 'Cannot book seat % on cancelled session %', NEW.seat_no, NEW.session_id;
    END IF;

    IF NEW.seat_no > v_capacity THEN
        RAISE EXCEPTION 'Seat % exceeds session % capacity of %', NEW.seat_no, NEW.session_id, v_capacity;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_booking_enforce_capacity
    BEFORE INSERT OR UPDATE ON booking
    FOR EACH ROW
    EXECUTE FUNCTION fn_enforce_booking_capacity();

CREATE OR REPLACE FUNCTION fn_prevent_audit_mutation()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'AUDIT_LOG is append-only; % operations are forbidden', TG_OP;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_audit_log_append_only
    BEFORE UPDATE OR DELETE ON audit_log
    FOR EACH ROW
    EXECUTE FUNCTION fn_prevent_audit_mutation();

-- =============================================================================
-- PERFORMANCE INDEXES
-- =============================================================================
CREATE INDEX idx_class_session_starts_at ON class_session (starts_at);
CREATE INDEX idx_booking_member_id       ON booking (member_id);
CREATE INDEX idx_booking_booked_at       ON booking (booked_at);
CREATE INDEX idx_membership_member_dates ON membership (member_id, start_date, end_date);
CREATE INDEX idx_plan_price_plan_dates   ON plan_price (plan_id, valid_from, valid_to);
CREATE INDEX idx_member_note_member_id   ON member_note (member_id);
CREATE INDEX idx_audit_log_changed_at    ON audit_log (changed_at);

COMMIT;
