# Akoma Fitness Studio — Data Model

## Overview

Akoma Fitness Studio currently tracks classes, members, plans, and bookings in three spreadsheets (`plans.csv`, `plan_changes.csv`, and `class_bookings.csv`). Because spreadsheets cannot enforce rules or preserve history when cells are overwritten, classes get overbooked, duplicate rows slip through, and past plan prices or subscriptions are lost whenever a charge is disputed.

This relational model replaces those spreadsheets with a PostgreSQL database that:

- **Blocks overbooking and double-booking** directly at the database level;
- **Preserves full history** of every member's plan periods and every plan's prices over time;
- **Tracks accountability** for who changed a booking, membership plan, or price, and when;
- **Supports virtual classes** alongside in-person studio sessions without table rewrites;
- **Answers all five business questions** reliably, including sessions and members with zero bookings.

---

## 1. Problems Found in the Legacy CSVs

Inspecting the three starter exports uncovered six data problems that the new schema must prevent:

| # | Problem | Evidence in the CSVs |
|---|---|---|
| F1 | **Overbooked session** | Strength on `2025-02-07 12:00` has a capacity of 8, yet holds **9** bookings. |
| F2 | **Duplicate booking hidden by email casing** | Row 95 (`KWAME.O@example.com`) repeats booking Row 6 (`kwame.o@example.com`, Pilates, `2025-02-04 12:00`). |
| F3 | **Repeated member and class data** | Member names, phone numbers, plans, and notes repeat across all 95 booking rows. |
| F4 | **Split plan history** | `class_bookings.csv` shows only `current_plan`, while past transitions sit separately in `plan_changes.csv`. |
| F5 | **Mixed free-form member notes** | General preferences and medical alerts (`"Knee injury…"`, `"Asthma…"`, `"Pregnant…"`) sit together in one repeated text column. |
| F6 | **Missing timestamps and omitted zero-activity records** | Bookings lack a `booked_at` timestamp, and unbooked sessions or inactive members do not appear in the booking export at all. |

---

## 2. Core Entities (12 Tables)

The studio is modeled as **12 single-purpose tables** in Third Normal Form (3NF), grouped into four functional areas:

| Area | Entity | What One Row Represents |
|---|---|---|
| **People & Notes** | **MEMBER** | One studio member, stored once with a unique lowercase email. |
| | **MEMBER_NOTE** | One free-form note or health alert attached to a member. |
| | **STAFF** | One front-desk worker or owner who performs recorded changes. |
| | **TRAINER** | One instructor who leads class sessions. |
| **Plans & History** | **PLAN** | One membership tier (`MONTHLY`, `CLASS_PACK`, `PAY_AS_YOU_GO`). |
| | **PLAN_PRICE** | One price for a plan, valid across a specific date range, with the staff member who set it. |
| | **MEMBERSHIP** | One period during which a member held a plan, recording who made the switch. |
| **Classes & Rooms** | **CLASS** | One workout format (Yoga, Spin, HIIT, Pilates, Strength) and its seat capacity. |
| | **ROOM** | One physical studio room used for in-person sessions. |
| | **CLASS_SESSION** | One scheduled run of a class at a specific date and time. |
| **Bookings & Audit** | **BOOKING** | One member's reserved seat in a scheduled class session. |
| | **AUDIT_LOG** | One permanent record of who changed a booking or price, what changed, and when. |

---

## 3. Conceptual ERD

![Conceptual ERD](erd-conceptual.png)

How the entities fit together in plain business terms:

- **Bookings:** A member makes zero or many bookings, and a class session receives zero or many bookings. Allowing zero keeps unbooked sessions and never-booked members visible in reports. (`BOOKING` resolves the many-to-many relationship between members and sessions.)
- **Scheduling:** A class is scheduled as zero or many sessions, each led by one trainer. An in-person session occupies one room; a virtual session uses none.
- **Plans & Pricing:** A member holds zero or many memberships over time, each linked to one plan. Every plan has one or more effective-dated prices over time.
- **Notes & Auditing:** A member can have zero or many notes. Staff members record plan changes (`MEMBERSHIP.changed_by`), price updates (`PLAN_PRICE.set_by`), and audited booking or price edits (`AUDIT_LOG.staff_id`).

---

## 4. Logical ERD & Enforced Rules

![Logical ERD](logical-erd.png)

### Rules Enforced by the Database

Rather than trusting application code alone to remember business rules, the schema makes invalid states impossible to save:

| Business Rule | How the Schema Enforces It |
|---|---|
| **No overbooking past capacity** | Each confirmed booking claims a `seat_no` from `1` to `capacity`, while cancelled bookings clear `seat_no` to `NULL`: `CHECK ((status = 'CONFIRMED' AND seat_no BETWEEN 1 AND capacity) OR (status = 'CANCELLED' AND seat_no IS NULL))`. A partial unique index on `(session_id, seat_no) WHERE status = 'CONFIRMED'` ensures each seat is held by at most one member at a time. |
| **Safe capacity updates** | `capacity` is defined on `CLASS` and propagated to `CLASS_SESSION` and `BOOKING` via composite foreign keys (`ON UPDATE CASCADE`). Lowering a class's capacity updates child rows automatically—and PostgreSQL blocks the change if any confirmed `seat_no` exceeds the new limit. Cancelled rows (`seat_no IS NULL`) never block a valid capacity reduction. |
| **No duplicate active bookings** | A partial unique index on `booking (member_id, session_id) WHERE status = 'CONFIRMED'` prevents a member from booking the same session twice, while still allowing them to re-book if a previous booking was cancelled. |
| **No trainer or room clashes** | `UNIQUE (trainer_id, starts_at)` prevents a trainer from leading two sessions at the same time; `UNIQUE (room_id, starts_at)` prevents two sessions in the same room at the same time. |
| **Virtual class support** | `CLASS_SESSION` stores `delivery_mode` (`'IN_PERSON'` or `'VIRTUAL'`) and an optional `meeting_url`. `CHECK (delivery_mode = 'IN_PERSON' OR room_id IS NULL)` ensures virtual sessions never occupy a physical room. |
| **One lowercase email per member** | `CHECK (email = lower(email))` paired with `UNIQUE (email)` on `MEMBER` prevents duplicate accounts caused by capitalization. |
| **One active plan and one active price** | Partial unique indexes (`WHERE end_date IS NULL` on `MEMBERSHIP` and `WHERE valid_to IS NULL` on `PLAN_PRICE`) allow only one open-ended row per member or plan. `CHECK` constraints enforce `end_date > start_date` and `valid_to > valid_from`. |
| **Protected history and atomic audit trail** | `ON DELETE RESTRICT` prevents deleting members, plans, or sessions that have booking or membership history (`MEMBER_NOTE` uses `ON DELETE CASCADE` because notes have no standalone meaning without their member). The Java data-access layer writes to `AUDIT_LOG` inside the **same transaction** as every booking or price change so neither can succeed without the other. |

### Why `capacity` Appears on `CLASS_SESSION` and `BOOKING`

`capacity` belongs to `CLASS`, and that is the only place it is edited. Because a SQL `CHECK` constraint can inspect only columns in its own row, `BOOKING` needs a copy of `capacity` to verify `seat_no BETWEEN 1 AND capacity` declaratively without triggers. Propagating `capacity` through composite foreign keys—`(class_id, capacity)` into `CLASS_SESSION` and `(session_id, capacity)` into `BOOKING`—with `ON UPDATE CASCADE` makes it impossible for child rows to disagree with `CLASS`. This is a **controlled dependency**, not an update-anomaly violation of 3NF.

### Answering the Five Business Questions

| Question | Query Approach |
|---|---|
| **Q1:** February session fill % (including empty sessions) | `CLASS_SESSION` `LEFT JOIN` confirmed `BOOKING` rows, joined to `CLASS` for name and capacity. |
| **Q2:** Trainers ranked by February bookings | `TRAINER` `LEFT JOIN` `CLASS_SESSION` `LEFT JOIN` confirmed `BOOKING` rows, grouped by trainer. |
| **Q3:** Members with no booking in the last 30 days | `MEMBER` filtered with `NOT EXISTS` for confirmed bookings in the 30-day window ending `2025-02-28` (captures both lapsed and never-booked members). |
| **Q4:** Kwame Owusu's bookings and plan at booking time | Join `BOOKING` → `CLASS_SESSION` → `CLASS`, and match `MEMBERSHIP` where the booking date falls inside `[start_date, end_date)`. |
| **Q5:** Yaa Boateng's active plan on `2025-02-01` | Match `MEMBERSHIP` where `start_date <= DATE '2025-02-01'` and `(end_date IS NULL OR end_date > DATE '2025-02-01')`. |

---

## 5. Ambiguity & Decision Log

Every gap in the brief and every anomaly in the legacy CSVs is recorded below with an explicit decision and rationale:

| # | Unclear Item or Data Gap | Decision | Why |
|---|---|---|---|
| A1 | Does capacity belong to a class type or each session? | Store `capacity` on **CLASS** and pass it down via composite foreign keys. | Every session of a given class in the CSV shares the exact same capacity. |
| A2 | Are trainers fixed to a class type? | Store `trainer_id` on **CLASS_SESSION**. | Allows cover trainers on individual sessions and lets `UNIQUE (trainer_id, starts_at)` catch clashes. |
| A3 | Which of the 9 Strength bookings (`2025-02-07 12:00`, capacity 8) is the excess row? | Load bookings 86–93 (seats 1–8) and exclude **booking 94** for owner confirmation. | Without `booked_at` timestamps, excluding the highest booking ID is the most consistent heuristic. |
| A4 | Is row 95 (`KWAME.O@example.com`) a separate booking or a duplicate? | Exclude row 95 as a **duplicate** of booking 6. | Same member, phone number, and Pilates session; only email capitalization differs. |
| A5 | When did initial member plans start? | Set `start_date = 2025-01-01` and `changed_by = NULL` (marked as initial import). | Join dates are missing from the CSVs, and `2025-01-01` precedes all recorded activity. |
| A6 | When did initial plan prices start, and who set them? | Set `valid_from = 2025-01-01` and `set_by = NULL` (initial import). | `plans.csv` lists current prices without effective dates; all future price changes record a `staff_id`. |
| A7 | On a plan-switch date, which plan applies that day? | The **new** plan, using half-open `[start_date, end_date)` ranges. | Setting the old plan's `end_date` equal to the new plan's `start_date` prevents gaps or overlaps on the transition day. |
| A8 | Q4 asks for the plan *"when he made it"*, but imported bookings lack `booked_at`. | Use the **session date** for imported rows and `booked_at` for all new bookings. | Session date is the closest reliable date available in the legacy export. |
| A9 | Who is `"Owner"` in `plan_changes.csv`? | Store as a `STAFF` row (`full_name = 'Owner'`, `role = 'OWNER'`). | The CSV records the title rather than a personal name. |
| A10 | Are `"Front desk (Esi)"` and member Esi Quaye the same person? | Keep them as **separate rows** in `STAFF` and `MEMBER`. | No evidence in the files confirms they are the same individual. |
| A11 | Rooms are required for clash checks, but absent from the CSVs. | Create the `ROOM` table and leave `room_id` `NULL` on imported sessions. | Enables room clash enforcement as soon as rooms are assigned without inventing fake room assignments. |
| A12 | How long do sessions last? | Omit duration and detect clashes on exact `starts_at` timestamps. | Session lengths are not provided in the brief or CSVs. |
| A13 | Should member notes live in PostgreSQL or a document database? | Store in PostgreSQL in `MEMBER_NOTE` (extensible with `jsonb` metadata later if needed). | Notes are short, low-volume, and always fetched with member profiles; a second database adds unnecessary operational and security overhead. |
| A14 | How will upcoming virtual classes be supported? | Add `delivery_mode` (`IN_PERSON` / `VIRTUAL`) and optional `meeting_url` on `CLASS_SESSION`. | Supports online sessions with zero table rewrites while keeping trainer and capacity rules intact. |
| A15 | Should `AUDIT_LOG` use database triggers or Java DAO code, and what about self-service actions? | Write to `AUDIT_LOG` inside the **Java DAO transaction**; leave `staff_id` nullable (or use a dedicated `System / Self-Service` staff row) when a member acts without staff intervention. | Keeps auditing explicit, testable, and aligned with JDBC transactions, while preserving clear actor attribution. |
| A16 | What date anchors Q3's *"last 30 days"* window on 2025 data? | Anchor Q3 to a query parameter defaulting to `2025-02-28` (per `BUSINESS_QUESTIONS.md`) rather than `CURRENT_DATE`. | Running `CURRENT_DATE` against historical 2025 data would falsely mark every member as inactive. |
| A17 | What happens to a seat when a booking is cancelled? | Update `status = 'CANCELLED'`, clear `seat_no = NULL`, and log the change in `AUDIT_LOG`. | Preserves cancellation history, frees the seat immediately via the partial unique index, and prevents cancelled rows from blocking future capacity reductions. |