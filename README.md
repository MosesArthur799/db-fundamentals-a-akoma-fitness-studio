# Akoma Fitness Studio — Relational Database & Java JDBC Data Access Layer

A normalized PostgreSQL database (`akoma_fitness`) and Java JDBC data-access layer that replace Akoma Fitness Studio's legacy CSV spreadsheets (`plans.csv`, `plan_changes.csv`, `class_bookings.csv`). It enforces studio capacity, seat uniqueness, lowercase email normalization, point-in-time pricing history, and an append-only audit trail directly in the database and transactional DAO layer.

**Pre-coding design:** `MODEL.md`, `erd-conceptual.png`, and `logical-erd.png` were written before any SQL or Java code. They document the conceptual model, the 3NF logical schema, and every ambiguity found in the raw CSV files. They are kept unchanged as the design record. This README describes what was built and why.

**Core engineering rules:** Every table follows Third Normal Form (3NF) with strict foreign keys and `CHECK` constraints, every SQL query in Java uses parameterized `PreparedStatement`s (never string concatenation), and every booking change that requires an audit entry runs inside a single atomic JDBC transaction.

---

## 1. Deliverables Map

| # | Brief deliverable | Where it is |
| :--- | :--- | :--- |
| 1 | Pre-coding data model, ERDs, and Ambiguity Log | `MODEL.md`, `erd-conceptual.png`, `logical-erd.png` |
| 2 | PostgreSQL 3NF schema (12 tables, constraints, triggers, indexes) | `sql/01_schema.sql` |
| 3 | Cleaned seed data and rejected CSV anomaly audit records | `sql/02_seed.sql` |
| 4 | SQL answers to all 5 business questions + overbooking proof | `sql/03_queries.sql`, `BUSINESS_QUESTIONS.md` |
| 5 | Java 21 JDBC data-access layer (`Member` & `Booking` CRUD + audit transactions) | `java-dal/src/main/java/com/akomafitness/` |
| 6 | Original raw CSV exports preserved for traceability | `data/plans.csv`, `data/plan_changes.csv`, `data/class_bookings.csv` |

---

## 2. Business Rules & Legacy Data Anomalies

- **Session capacity is strictly enforced:** Each session has a fixed capacity (`8`, `10`, or `12` in studio; `20` virtual). Active bookings (`BOOKED` or `ATTENDED`) must hold a seat number between `1` and `capacity`. A database trigger blocks any booking that exceeds capacity.
- **One active seat per member and per spot:** Partial unique indexes prevent two active bookings from claiming the same `(session_id, seat_no)` or the same member from booking the same session twice. Cancelled bookings free up the seat without deleting history.
- **Emails are normalized to lowercase:** `MEMBER` enforces `email = LOWER(email)` and `UNIQUE(email)` so mixed-case duplicates cannot create duplicate accounts or duplicate bookings.
- **Plans and prices are tracked over time:** `MEMBERSHIP` (`start_date`, `end_date`) and `PLAN_PRICE` (`valid_from`, `valid_to`) store historical intervals instead of overwriting a member's current plan.

| Plan Code | Default Price (GHS) | Billing Model |
| :--- | :--- | :--- |
| `PAY_AS_YOU_GO` | `25.00` | Single-session drop-in rate |
| `CLASS_PACK` | `120.00` | Multi-class bundle rate |
| `MONTHLY` | `200.00` | Unlimited monthly membership |

- **Audit trail is append-only:** `AUDIT_LOG` uses an exclusive arc (`num_nonnulls(booking_id, membership_id, plan_price_id, session_id, note_id) = 1`) and a trigger that forbids `UPDATE` or `DELETE` rows.
- **Legacy CSV anomalies cleaned during migration (`sql/02_seed.sql`):**
  - **Row 95 (`class_bookings.csv`):** `KWAME.O@example.com` attempted a duplicate booking for a Pilates session already booked by `kwame.o@example.com`. Rejected and logged in `audit_log`.
  - **Row 94 (`class_bookings.csv`):** Esi Quaye attempted a 9th booking on the `2025-02-07 12:00` Strength session whose capacity was `8`. Rejected and logged in `audit_log`.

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

**Database Layer (`sql/`):** `01_schema.sql` creates 12 normalized tables (`staff`, `instructor`, `room`, `class_type`, `class_session`, `member`, `plan`, `plan_price`, `membership`, `booking`, `member_note`, `audit_log`). Integrity rules live inside PostgreSQL so any client—SQL script, admin tool, or Java app—is subject to the exact same constraints.

**Java Data-Access Layer (`java-dal/`):**
- `DbConfig` opens JDBC connections using environment variables (`AKOMA_DB_URL`, `AKOMA_DB_USER`, `AKOMA_DB_PASSWORD`) requiring `AKOMA_DB_PASSWORD` from the environment and defaulting URL/user to `jdbc:postgresql://localhost:5432/akoma_fitness` and `postgres`.
- `Member` and `Booking` are plain domain classes using `java.time.OffsetDateTime`. No `java.sql` types leak out of the DAO classes.
- `MemberDao` and `BookingDao` run all queries through parameterized `PreparedStatement`s and wrap `SQLException`s in `DataAccessException` with the original cause preserved.
- `BookingDao.createWithAudit` and `BookingDao.updateStatusWithAudit` disable auto-commit (`conn.setAutoCommit(false)`), execute the `booking` write and the `audit_log` insert together, and roll back both if either fails.
- `Main` runs a full command-line walkthrough of `Member` CRUD, `Booking` CRUD with atomic audit logging, and an overbooking attempt that PostgreSQL rejects.

---

## 5. Key Design Decisions and Why

| Problem in Legacy CSVs | Design Decision | Where Enforced |
| :--- | :--- | :--- |
| Overbooked classes (9 bookings in an 8-seat Strength class) | Track `seat_no` per booking, index active seats uniquely, and validate `seat_no <= session.capacity` via trigger | `sql/01_schema.sql` (`trg_booking_enforce_capacity`) |
| Duplicate bookings via uppercase email (`KWAME.O@example.com`) | Enforce lowercase email `CHECK` + `UNIQUE(email)` and unique active `(session_id, member_id)` | `sql/01_schema.sql` (`member`, `booking`) |
| Overwriting a member's plan erases billing history | Store dated intervals in `membership` and `plan_price` instead of a single `plan_id` on `member` | `sql/01_schema.sql`, `sql/03_queries.sql` (Q4, Q5) |
| No record of who changed a booking or switched a plan | Require every mutation to write a single-target row into append-only `audit_log` inside one transaction | `sql/01_schema.sql` (`audit_log`), `BookingDao.java` |
| SQL injection risk and `java.sql` types leaking into app code | Use `?` placeholders in `PreparedStatement`s and map `ResultSet` rows to `Member` and `Booking` objects | `MemberDao.java`, `BookingDao.java` |

---

## 6. Extending the System (Virtual Classes & Member Notes)

- **Adding virtual classes (no table rebuild required):**
  1. `CLASS_SESSION` already includes `delivery_mode` (`'IN_PERSON'` or `'VIRTUAL'`) and allows `room_id` to be `NULL` when `delivery_mode = 'VIRTUAL'`.
  2. Insert a new `class_session` row with `delivery_mode = 'VIRTUAL'`, `room_id = NULL`, and the desired virtual `capacity` (as demonstrated by Session 22 in `sql/02_seed.sql`).
  3. Existing booking constraints, capacity triggers, and `BookingDao` methods work automatically without code changes.
- **Recording member notes (injuries, preferences):**
  1. Insert rows into `MEMBER_NOTE` linked to `member_id` and `created_by` (`staff_id`).
  2. If structured note tags are needed later, a `jsonb` metadata column can be added to `MEMBER_NOTE` without altering `MEMBER` or `BOOKING`.

---

## 7. Validation, Constraint Enforcement, and Exception Handling

`DataAccessException` extends `RuntimeException` and always keeps the underlying `SQLException` as its cause.

| Failure Scenario | Database / Java Rule | Raised By | Handled / Verified In |
| :--- | :--- | :--- | :--- |
| Seat number exceeds session capacity | `fn_enforce_booking_capacity()` trigger raises PostgreSQL exception | PostgreSQL -> `DataAccessException` | `sql/03_queries.sql` (`DO` block), `Main.java` |
| Duplicate active seat or duplicate active member in same session | Partial unique indexes `idx_booking_active_seat` and `idx_booking_active_member` | PostgreSQL -> `DataAccessException` | `sql/02_seed.sql` (row 95 rejected) |
| Invalid member email format or duplicate email | `CHECK (email = LOWER(email))` and `UNIQUE(email)` | PostgreSQL -> `DataAccessException` | `sql/01_schema.sql`, `MemberDao.java` |
| Audit row targets 0 or >1 parent tables | `CHECK (num_nonnulls(...) = 1)` on `audit_log` | PostgreSQL -> `DataAccessException` | `sql/01_schema.sql`, `BookingDao.java` |
| Attempt to `UPDATE` or `DELETE` an `audit_log` row | `trg_audit_log_append_only` trigger blocks mutation | PostgreSQL | `sql/01_schema.sql` |
| Failure mid-transaction during audited booking create/cancel | `conn.rollback()` reverts both `booking` and `audit_log` writes | `BookingDao.java` | `BookingDao.createWithAudit`, `updateStatusWithAudit` |

---

## 8. Business Queries & Verification Proof

`sql/03_queries.sql` answers all 5 questions in `BUSINESS_QUESTIONS.md` using reference date `2025-02-28`:

| Query | Business Question | Key Result Verified on `akoma_fitness` |
| :--- | :--- | :--- |
| **Q1** | How full was each class last month (Feb 2025)? | Returns all 21 February sessions via `LEFT JOIN`, including `100.0%` for Feb 07 Strength (`8/8`) and `0.0%` for unbooked Feb 28 sessions. |
| **Q2** | Which trainers are the most booked? | Ranks February bookings: **Comfort A.** (`44`), **Daniel K.** (`27`), **Priscilla O.** (`20`). |
| **Q3** | Which members have quietly stopped coming? | Flags members with no bookings in the 30 days before `2025-02-28`: **Mensah Tetteh** (`NULL` / never booked), **Abena Osei** (`39` days), **Kojo Anane** (`39` days). |
| **Q4** | A member's booking history for a disputed charge | Joins `booking`, `membership`, and `plan_price` on booking date for **Kwame Owusu**, proving `PAY_AS_YOU_GO` (`GHS 25.00`) before Feb 10 and `MONTHLY` (`GHS 200.00`) from Feb 10 onward. |
| **Q5** | Which plan was a member on, on a given date? | Evaluates date bounds for **Yaa Boateng** on `2025-02-01`, returning `MONTHLY` (`GHS 200.00`). |
| **Proof** | Can a full class accept one more booking? | `DO $$` block attempts seat `9` on Session `6` (`capacity = 8`) and confirms PostgreSQL raises: `Seat 9 exceeds session 6 capacity of 8`. |

---

## 9. Requirements, Setup, and Commands

- **Database:** PostgreSQL 15+
- **Java:** Java 21+ (compiled and verified on OpenJDK 27.0.1)
- **JDBC Driver:** `org.postgresql:postgresql:42.7.5` (included at `java-dal/lib/postgresql-42.7.5.jar`)

### Step 1: Build and Seed the Database
1. Create a PostgreSQL database named `akoma_fitness`.
2. Run `sql/01_schema.sql` in pgAdmin 4 Query Tool or `psql`:
   ```powershell
   psql -U postgres -d akoma_fitness -f sql/01_schema.sql
   ```
3. Run `sql/02_seed.sql`:
   ```powershell
   psql -U postgres -d akoma_fitness -f sql/02_seed.sql
   ```
4. Run `sql/03_queries.sql` to verify Q1–Q5 and the overbooking trigger:
   ```powershell
   psql -U postgres -d akoma_fitness -f sql/03_queries.sql
   ```

### Step 2: Compile and Run the Java DAL Demo
Set `AKOMA_DB_PASSWORD` in your environment, compile, and run `com.akomafitness.Main`:

```powershell
$env:AKOMA_DB_URL = "jdbc:postgresql://localhost:5432/akoma_fitness"
$env:AKOMA_DB_USER = "postgres"
$env:AKOMA_DB_PASSWORD = "<your-postgres-password>"

New-Item -ItemType Directory -Force -Path "java-dal\out" | Out-Null
javac -cp "java-dal\lib\postgresql-42.7.5.jar" -d "java-dal\out" (Get-ChildItem -Path "java-dal\src\main\java" -Recurse -Filter "*.java").FullName
java -cp "java-dal\lib\postgresql-42.7.5.jar;java-dal\out" com.akomafitness.Main
```

Expected console output:

```text
=== 1. MEMBER CRUD DEMO ===
Initial seeded member count: 12
Created: Member{id=13, fullName='Kwabena Boateng', email='kwabena.test@example.com', phone='0244009988', status='ACTIVE', joinedAt=...}
Read by ID: Member{id=13, fullName='Kwabena Boateng', email='kwabena.test@example.com', phone='0244009988', status='ACTIVE', joinedAt=...}
Updated phone & status: true -> Member{id=13, fullName='Kwabena Boateng', email='kwabena.test@example.com', phone='0551112233', status='PAUSED', joinedAt=...}
Deleted temporary member: true

=== 2. BOOKING CRUD & ATOMIC AUDIT LOG DEMO ===
Created standalone booking: Booking{id=95, memberId=1, sessionId=22, seatNo=1, status='BOOKED', bookedBy=2, bookedAt=...}
Deleted standalone booking: true
Created audited booking: Booking{id=96, memberId=1, sessionId=21, seatNo=1, status='BOOKED', bookedBy=2, bookedAt=...}
Session 21 bookings count: 1
Cancelled audited booking: true -> Booking{id=96, memberId=1, sessionId=21, seatNo=1, status='CANCELLED', bookedBy=2, bookedAt=...}

=== 3. DATABASE CAPACITY ENFORCEMENT PROOF ===
PostgreSQL blocked overbooking as expected -> Failed to create booking: ERROR: Seat 9 exceeds session 6 capacity of 8
  Where: PL/pgSQL function fn_enforce_booking_capacity() line 16 at RAISE
```

---

## 10. What Was Kept, Cleaned, or Built New

| Item | Decision | Reason |
| :--- | :--- | :--- |
| Raw CSV files (`data/*.csv`) | Kept unchanged | Preserved as immutable source evidence for grading and audit verification. |
| 93 valid bookings, 12 members, 3 plans, 22 sessions | Cleaned & normalized | Standardized mixed-case emails, separated lookup entities, and loaded into `sql/02_seed.sql`. |
| CSV row 94 (overflow booking) & row 95 (duplicate email booking) | Rejected & audited | Prevented corrupting the database while logging both rejections in `audit_log`. |
| 12-table 3NF schema & triggers (`sql/01_schema.sql`) | Built new | Enforces capacity, seat uniqueness, lowercase emails, temporal pricing, and append-only auditing in PostgreSQL. |
| Business queries & rule proof (`sql/03_queries.sql`) | Built new | Answers Q1–Q5 with `LEFT JOIN` and date-interval logic and proves PostgreSQL blocks overbooking. |
| Java JDBC DAL (`java-dal/`) | Built new | Provides parameterized `MemberDao` and `BookingDao` CRUD with atomic `audit_log` transactions. |

---

## 11. Design Decisions & Assumptions Made

- **Reference date for relative queries:** Because the CSV dataset spans January–February 2025, `sql/03_queries.sql` anchors "last month" to February 2025 (`2025-02-01` to `2025-03-01`) and "last 30 days" to `2025-02-28` so query outputs remain deterministic regardless of when the script is executed.
- **Seat numbers assigned chronologically:** Legacy bookings had no seat column; `sql/02_seed.sql` assigns sequential `seat_no` values (`1..N`) per session in booking timestamp order so every active seat satisfies `1 <= seat_no <= capacity`.
- **Single-target exclusive arc on `audit_log`:** Rather than storing an untyped `(table_name, record_id)` pair with no foreign-key integrity, `audit_log` uses five nullable foreign keys constrained by `num_nonnulls(...) = 1` so PostgreSQL guarantees every audit entry points to a real parent row.
- **Cancellation preserves history:** Cancelling a booking updates `status` to `'CANCELLED'` and records a `'CANCEL'` entry in `audit_log` instead of deleting the row, freeing the seat via partial unique indexes while keeping a complete history for billing disputes.