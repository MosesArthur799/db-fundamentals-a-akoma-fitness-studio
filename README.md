# Akoma Fitness Studio — Relational Database & Java JDBC Data Access Layer

A normalized PostgreSQL database (`akoma_fitness`) and Java JDBC data-access layer that replace Akoma Fitness Studio's legacy CSV spreadsheets (`plans.csv`, `plan_changes.csv`, `class_bookings.csv`). It enforces studio capacity, seat uniqueness, lowercase email normalization, point-in-time pricing and membership history, and transactional audit logging directly in PostgreSQL and the Java DAO layer.

**Pre-coding design:** `MODEL.md`, `erd-conceptual.png`, and `logical-erd.png` were written before any SQL or Java code. They document the conceptual model, the 3NF logical schema, and every ambiguity found in the raw CSV files. They are kept unchanged as the design record. This README describes what was built and why.

**Core engineering rules:** Every table follows Third Normal Form (3NF) with strict foreign keys and declarative `CHECK` constraints (zero triggers), every SQL query in Java uses parameterized `PreparedStatement`s (never string concatenation), and every booking change in `BookingDao` writes to `audit_log` inside the same atomic JDBC transaction.

---

## 1. Deliverables Map

| # | Brief deliverable | Where it is |
| :--- | :--- | :--- |
| 1 | Pre-coding data model, ERDs, and Ambiguity Log | `MODEL.md`, `erd-conceptual.png`, `logical-erd.png` |
| 2 | PostgreSQL 3NF schema (12 tables, declarative constraints, indexes) | `sql/01_schema.sql` |
| 3 | Cleaned seed data loaded strictly from `data/*.csv` | `sql/02_seed.sql` |
| 4 | SQL answers to all 5 business questions + constraint tests | `sql/03_queries.sql`, `BUSINESS_QUESTIONS.md` |
| 5 | Java 21 JDBC data-access layer (`Member` & `Booking` CRUD + audit transactions) | `java-dal/src/main/java/com/akomafitness/` |
| 6 | Original raw CSV exports preserved for traceability | `data/plans.csv`, `data/plan_changes.csv`, `data/class_bookings.csv` |

---

## 2. Business Rules & Legacy Data Anomalies

- **Session capacity is strictly enforced without triggers:** `capacity` lives on `class` and is propagated to `class_session` and `booking` through composite foreign keys (`(class_id, capacity)` and `(session_id, capacity)`) with `ON UPDATE CASCADE` and `ON DELETE RESTRICT`. Confirmed bookings must satisfy `CHECK ((status = 'CONFIRMED' AND seat_no BETWEEN 1 AND capacity) OR (status = 'CANCELLED' AND seat_no IS NULL))`. Any attempt to book past capacity, forge a higher `capacity` on `booking`, or lower `class.capacity` below an existing confirmed `seat_no` is rejected by PostgreSQL.
- **One active seat per member and per spot:** Partial unique indexes on `(session_id, seat_no) WHERE status = 'CONFIRMED'` and `(member_id, session_id) WHERE status = 'CONFIRMED'` prevent seat collisions and duplicate active bookings while allowing re-booking after cancellation.
- **Emails are normalized to lowercase:** `member` enforces `CHECK (email = lower(email))` and `UNIQUE (email)` so mixed-case duplicates cannot create duplicate accounts or bookings.
- **Plans and prices use half-open `[start_date, end_date)` intervals:** `membership` (`start_date`, `end_date`) and `plan_price` (`valid_from`, `valid_to`) preserve full history with partial unique indexes allowing at most one open-ended row per member or plan. On a plan-switch date, the old row's `end_date` equals the new row's `start_date`.

| Plan Code | Default Price (GHS) | Billing Unit |
| :--- | :--- | :--- |
| `MONTHLY` | `200.00` | `per month` |
| `CLASS_PACK` | `180.00` | `per 10 classes` |
| `PAY_AS_YOU_GO` | `25.00` | `per class` |

- **Audit trail:** `audit_log` tracks booking and plan-price changes with `table_name` (`'booking'` or `'plan_price'`), `record_id`, nullable `staff_id`, `changed_at`, `old_data` (`jsonb`), and `new_data` (`jsonb`). `record_id` cannot be a foreign key because it can point to either `booking` or `plan_price`; `table_name` says which. The Java DAO layer records every booking create, update, and cancel alongside its `audit_log` entry in a single transaction.
- **Legacy CSV anomalies cleaned during migration (`sql/02_seed.sql`):**
  - **Row 94 (`class_bookings.csv`):** Esi Quaye attempted a 9th booking on the `2025-02-07 12:00` Strength session whose capacity was `8`. Excluded from `booking` (seats 1–8 kept).
  - **Row 95 (`class_bookings.csv`):** `KWAME.O@example.com` repeated booking Row 6 (`kwame.o@example.com`, `2025-02-04 12:00` Pilates). Excluded as a duplicate.

---

## 3. Project Structure

```text
db-fundamentals-a-akoma-fitness-studio/
├── data/
│   ├── class_bookings.csv
│   ├── plan_changes.csv
│   └── plans.csv
├── sql/
│   ├── 01_schema.sql
│   ├── 02_seed.sql
│   └── 03_queries.sql
├── java-dal/
│   ├── lib/
│   │   └── postgresql-42.7.5.jar
│   ├── src/main/java/com/akomafitness/
│   │   ├── config/
│   │   │   └── DbConfig.java
│   │   ├── dao/
│   │   │   ├── BookingDao.java
│   │   │   ├── DataAccessException.java
│   │   │   └── MemberDao.java
│   │   ├── model/
│   │   │   ├── Booking.java
│   │   │   └── Member.java
│   │   └── Main.java
│   ├── pom.xml
│   └── README.md
├── BUSINESS_QUESTIONS.md
├── MODEL.md
├── README.md
├── erd-conceptual.png
└── logical-erd.png
```

---

## 4. How the System & Java DAL Work

**Database Layer (`sql/`):** `01_schema.sql` creates 12 normalized tables (`staff`, `member`, `member_note`, `trainer`, `plan`, `plan_price`, `membership`, `class`, `room`, `class_session`, `booking`, `audit_log`). All integrity rules are enforced declaratively inside PostgreSQL so any client—SQL script, admin tool, or Java app—is subject to the exact same constraints.

**Java Data-Access Layer (`java-dal/`):**
- `DbConfig` opens JDBC connections using environment variables (`AKOMA_DB_URL`, `AKOMA_DB_USER`, `AKOMA_DB_PASSWORD`) or a gitignored local `.env` file, requiring `AKOMA_DB_PASSWORD` and defaulting URL/user to `jdbc:postgresql://localhost:5432/akoma_fitness` and `postgres`.
- `Member` (`memberId`, `fullName`, `email`, `phone`) and `Booking` (`bookingId`, `memberId`, `sessionId`, `capacity`, `seatNo`, `status`, `bookedAt`) match the schema columns cleanly with `java.time.OffsetDateTime` for `bookedAt`.
- `MemberDao` and `BookingDao` execute all queries with `?` placeholders in `PreparedStatement`s inside `try`-with-resources blocks and wrap `SQLException`s in `DataAccessException` with the original cause preserved.
- `BookingDao` exposes `create`, `findById`, `findBySessionId`, `updateSeat`, and `cancel` (no hard-delete method). `create` looks up the session's `capacity` from `class_session`, inserts the `booking` row, and inserts the `audit_log` row (`new_data` JSONB) in a single transaction (`setAutoCommit(false)` / `commit()` / `rollback()`). `updateSeat` and `cancel` capture `old_data` and `new_data` JSONB in the same transaction, with `cancel` setting `status = 'CANCELLED'` and `seat_no = NULL` to free the seat while preserving history.
- `Main` runs a walkthrough of `Member` CRUD, `Booking` CRUD (`create`, `findBySessionId`, `updateSeat`, `cancel`) with atomic audit logging on Session 20 (`2025-02-27 07:00` Strength), and an overbooking attempt on full Session 6 (`2025-02-07 12:00` Strength) that PostgreSQL rejects.

---

## 5. Key Design Decisions and Why

| Problem in Legacy CSVs | Design Decision | Where Enforced |
| :--- | :--- | :--- |
| Overbooked classes (9 bookings in an 8-seat Strength class) | Propagate `capacity` via composite FKs (`ON UPDATE CASCADE`), enforce `seat_no BETWEEN 1 AND capacity` for `CONFIRMED` rows, and index active seats uniquely | `sql/01_schema.sql` (`class`, `class_session`, `booking`) |
| Duplicate bookings via uppercase email (`KWAME.O@example.com`) | Enforce `CHECK (email = lower(email))` + `UNIQUE (email)` and unique confirmed `(member_id, session_id)` | `sql/01_schema.sql` (`member`, `booking`) |
| Overwriting a member's plan erases billing history | Store half-open `[start_date, end_date)` intervals in `membership` and `plan_price` with `staff_id` | `sql/01_schema.sql`, `sql/03_queries.sql` (Q4, Q5) |
| Missing `booked_at` timestamps and missing rooms in legacy CSVs | Allow `booked_at` and `room_id` to be `NULL` for imported rows; Q4 falls back to `COALESCE(b.booked_at::date, cs.starts_at::date)` | `sql/01_schema.sql`, `sql/02_seed.sql`, `sql/03_queries.sql` |
| No record of who created, changed, or cancelled a booking | Write `audit_log` rows (`old_data`, `new_data` JSONB) in the same JDBC transaction as every `BookingDao` mutation | `sql/01_schema.sql` (`audit_log`), `BookingDao.java` |

---

## 6. Extending the System (Virtual Classes & Member Notes)

- **Adding virtual classes (no table rebuild required):**
  1. `class_session` includes `delivery_mode` (`'IN_PERSON'` or `'VIRTUAL'`, defaulting to `'IN_PERSON'`) and optional `meeting_url`, with `CHECK (delivery_mode = 'IN_PERSON' OR room_id IS NULL)`.
  2. Insert a new `class_session` row with `delivery_mode = 'VIRTUAL'`, `room_id = NULL`, and `meeting_url` populated; capacity, trainer clash, and booking rules apply automatically.
- **Recording member notes (injuries, preferences):**
  1. Insert rows into `member_note` linked to `member_id` (`ON DELETE CASCADE`).
  2. Structured attributes can be added later without modifying `member` or `booking`.

---

## 7. Validation, Constraint Enforcement, and Exception Handling

`DataAccessException` extends `RuntimeException` and preserves the underlying `SQLException` cause.

| Failure Scenario | Database Rule | Raised By | Verified In |
| :--- | :--- | :--- | :--- |
| Seat number exceeds session capacity | `chk_booking_seat_status` (`seat_no BETWEEN 1 AND capacity`) | PostgreSQL → `DataAccessException` | `sql/03_queries.sql` (a), `Main.java` |
| Reusing an occupied confirmed seat | `uq_booking_confirmed_seat` partial unique index | PostgreSQL | `sql/03_queries.sql` (b) |
| Booking claims mismatched `capacity` | `fk_booking_session_capacity` composite FK `(session_id, capacity)` | PostgreSQL | `sql/03_queries.sql` (c) |
| Member books same session twice | `uq_booking_confirmed_member_session` partial unique index | PostgreSQL | `sql/03_queries.sql` (d) |
| Uppercase member email | `CHECK (email = lower(email))` | PostgreSQL | `sql/03_queries.sql` (e) |
| Lowering `class.capacity` below existing seat | `ON UPDATE CASCADE` + `chk_booking_seat_status` | PostgreSQL | `sql/03_queries.sql` (f) |
| Audit row targets an unsupported table | `CHECK (table_name IN ('booking', 'plan_price'))` | PostgreSQL | `sql/01_schema.sql` |
| Failure mid-transaction in `BookingDao` | `conn.rollback()` reverts both `booking` and `audit_log` writes | `BookingDao.java` | `BookingDao.create`, `updateSeat`, `cancel` |

---

## 8. Business Queries & Verification Proof

`sql/03_queries.sql` answers all 5 questions in `BUSINESS_QUESTIONS.md` using reference date `2025-02-28`:

| Query | Business Question | Key Result Verified on `akoma_fitness` |
| :--- | :--- | :--- |
| **Q1** | How full was each class last month (Feb 2025)? | Returns all 19 February sessions via `LEFT JOIN`, including `100.0%` for Feb 07 Strength (`8/8`). |
| **Q2** | Which trainers are the most booked? | Ranks February bookings: **Comfort A.** (`44`), **Daniel K.** (`27`), **Priscilla O.** (`20`). |
| **Q3** | Which members have quietly stopped coming? | Uses `NOT EXISTS` over the 30-day window ending `2025-02-28` and returns **Abena Osei** and **Kojo Anane** (last attended `2025-01-20`). |
| **Q4** | A member's booking history for a disputed charge | Joins `booking`, `membership`, and `plan_price` on `COALESCE(b.booked_at::date, cs.starts_at::date)` for **Kwame Owusu**: `PAY_AS_YOU_GO` (`25.00`) on Feb 03–07 and `MONTHLY` (`200.00`) from Feb 10 onward. |
| **Q5** | Which plan was a member on, on a given date? | Evaluates `[start_date, end_date)` for **Yaa Boateng** on `2025-02-01`, returning `MONTHLY` (`200.00`). |
| **Proof (a)–(f)** | Constraint failure & cancellation tests | All 6 invalid statements fail with the expected PostgreSQL errors; cancelling booking 88 (`CANCELLED`, `seat_no = NULL`) frees seat 3 for another member inside `BEGIN/ROLLBACK`. |

---

## 9. One Improvement Beyond the Brief

In `sql/01_schema.sql`, `booking` has partial unique indexes for `CONFIRMED` rows (`uq_booking_confirmed_seat`, `uq_booking_confirmed_member_session`), which PostgreSQL cannot use for queries that inspect **all** bookings (both `CONFIRMED` and `CANCELLED`) for a session—such as `BookingDao.findBySessionId(sessionId)` or audit lookups. Adding a full B-tree index `idx_booking_session_id ON booking (session_id)` enables direct index lookups without scanning unrelated rows.

Testing `SELECT booking_id, member_id, seat_no, status FROM booking WHERE session_id = 6;` with `SET enable_seqscan = off` before and after creating `idx_booking_session_id` (and without `uq_booking_confirmed_seat`):

**Before (`idx_booking_session_id` absent):**
```text
 Seq Scan on booking  (cost=0.00..21.50 rows=5 width=44) (actual time=0.056..0.060 rows=8.00 loops=1)
   Disabled: true
   Filter: (session_id = 6)
   Rows Removed by Filter: 85
   Buffers: shared hit=1
 Planning:
   Buffers: shared hit=120
 Planning Time: 7.817 ms
 Execution Time: 0.094 ms
```

**After (`CREATE INDEX idx_booking_session_id ON booking (session_id)`):**
```text
 Index Scan using idx_booking_session_id on booking  (cost=0.14..8.16 rows=1 width=44) (actual time=0.040..0.042 rows=8.00 loops=1)
   Index Cond: (session_id = 6)
   Index Searches: 1
   Buffers: shared hit=1 read=1
 Planning:
   Buffers: shared hit=71 read=2
 Planning Time: 8.374 ms
 Execution Time: 0.070 ms
```

The index eliminates the 85 discarded rows (`Rows Removed by Filter: 85`) and cuts execution time from `0.094 ms` to `0.070 ms` even on the 93-row seed dataset, and scales logarithmically as bookings grow.

---

## 10. Requirements, Setup, and Commands

- **Database:** PostgreSQL 18 (15+ compatible)
- **Java:** Java 21+ (compiled and verified on Microsoft OpenJDK 25)
- **JDBC Driver:** `org.postgresql:postgresql:42.7.5` (included at `java-dal/lib/postgresql-42.7.5.jar`)

### Step 1: Build, Seed, and Query the Database
```powershell
psql -U postgres -c "DROP DATABASE IF EXISTS akoma_fitness" -c "CREATE DATABASE akoma_fitness"
psql -U postgres -d akoma_fitness -v ON_ERROR_STOP=1 -f sql/01_schema.sql
psql -U postgres -d akoma_fitness -v ON_ERROR_STOP=1 -f sql/02_seed.sql
psql -U postgres -d akoma_fitness -f sql/03_queries.sql
```

### Step 2: Compile and Run the Java DAL Demo
Copy `.env.example` to `.env` (gitignored, never committed) and set `AKOMA_DB_PASSWORD` there, or set the environment variables in your shell, then compile and run `com.akomafitness.Main`:

```powershell
Copy-Item .env.example .env
# Edit .env locally with your PostgreSQL password

New-Item -ItemType Directory -Force -Path "java-dal\out" | Out-Null
javac -cp "java-dal\lib\postgresql-42.7.5.jar" -d "java-dal\out" (Get-ChildItem -Path "java-dal\src\main\java" -Recurse -Filter "*.java").FullName
java -cp "java-dal\lib\postgresql-42.7.5.jar;java-dal\out" com.akomafitness.Main
```

---

## 11. What Was Kept, Cleaned, or Built New

| Item | Decision | Reason |
| :--- | :--- | :--- |
| Raw CSV files (`data/*.csv`) and design docs (`MODEL.md`, `*.png`) | Kept unchanged | Preserved as immutable source data and pre-coding design record. |
| 11 members, 20 sessions, 93 bookings, 14 memberships, 3 plans/prices, 6 notes | Cleaned & normalized | Loaded strictly from `data/*.csv` with lowercase emails and sequential seats (`1..N`) per session. |
| CSV row 94 (overflow booking) & row 95 (duplicate email booking) | Excluded | Enforces capacity and duplicate rules from `MODEL.md` A3 & A4. |
| 12-table 3NF schema (`sql/01_schema.sql`) | Rebuilt to `MODEL.md` | Enforces capacity, seat uniqueness, lowercase emails, half-open intervals, and audit log declaratively without triggers. |
| Business queries & constraint tests (`sql/03_queries.sql`) | Rebuilt | Answers Q1–Q5 with `LEFT JOIN`, `NOT EXISTS`, and half-open intervals, and proves all 6 invalid mutations fail plus cancellation seat reuse succeeds. |
| Java JDBC DAL (`java-dal/`) | Updated to `MODEL.md` | Provides parameterized `MemberDao` and transactional `BookingDao` CRUD (`create`, `findById`, `findBySessionId`, `updateSeat`, `cancel`) with `audit_log` writes. |
