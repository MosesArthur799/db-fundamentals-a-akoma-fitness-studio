# Akoma Fitness Studio — Database and Java Data-Access Layer

Akoma Fitness Studio kept its members, classes, plans and bookings in spreadsheets. This project replaces
them with a PostgreSQL database and a small Java program that reads and writes it.

The database itself makes sure that:
- a class can **never** be booked past its capacity,
- a member's plan history and every plan price are **kept**, never overwritten,
- every change to a booking records **who** made it and **when**.

**Design first:** `MODEL.md`, `erd-conceptual.png` and `logical-erd.png` were written and committed
before any SQL or Java code, and have not been changed since. This README explains what was built.

---

## 1. Where each deliverable is

| # | Deliverable | Where |
| :--- | :--- | :--- |
| 1 | Data model, ERDs and ambiguity log | `MODEL.md`, `erd-conceptual.png`, `logical-erd.png` |
| 2 | Database tables and rules (12 tables, 3NF) | `sql/01_schema.sql` |
| 3 | Data loaded from the CSV files | `sql/02_seed.sql` |
| 4 | SQL answers to the 5 business questions, plus rule tests | `sql/03_queries.sql` |
| 5 | Java data-access layer for `Member` and `Booking`, plus a demo | `java-dal/` |
| 6 | Design rationale and one improvement | Sections 5, 6, 6a and 9 below |

---

## 2. The main rules and how the database enforces them

**No overbooking (no triggers needed).** Every confirmed booking takes a seat number from 1 to the class
capacity, and each seat in a session can be taken only once. When every seat is taken, there is no seat
number left, so PostgreSQL refuses the next booking. Three rules work together:
1. `CHECK (seat_no IS NOT NULL AND seat_no BETWEEN 1 AND capacity)` for confirmed bookings
   (the `IS NOT NULL` matters: a CHECK lets an unknown/NULL result through, so without it a confirmed
   booking with an empty seat could be added on top of a full class),
2. a unique index on `(session_id, seat_no)` for confirmed bookings,
3. a foreign key `(session_id, capacity)` so a booking cannot pretend its class is bigger than it is.

`capacity` is set once on `class` and copied to `class_session` and `booking` through foreign keys with
`ON UPDATE CASCADE`, so the copies always match. If someone shrinks a class below the seats already taken,
the seat check refuses it.

**No double bookings.** A member can have only one confirmed booking per session, a trainer cannot teach
two sessions at the same time, and a room cannot host two sessions at the same time.

**Lowercase emails.** `CHECK (email = lower(email))` and `UNIQUE (email)`, so `KWAME.O@` and `kwame.o@`
can never be two different members.

**History is kept.** `membership` (start_date, end_date) and `plan_price` (valid_from, valid_to) get a new
row for every change instead of overwriting the old one. A member is on a plan on day d when
`start_date <= d AND (end_date IS NULL OR d < end_date)`. Each member has only one current plan and each
plan only one current price (the row with no end date).

**Audit log.** Every change to a booking writes one `audit_log` row: who (`staff_id`), what
(`table_name` + `record_id`), the action, when (`changed_at`), and the row before and after
(`old_data` / `new_data`). The Java code writes it in the **same transaction** as the change.
`record_id` is not a foreign key, because it can point to a booking or a plan price; `table_name` says which.

**Two CSV rows were not loaded** (see `MODEL.md` A3 and A4):
- **Booking 94:** the 9th booking in the 8-seat Strength class on 2025-02-07.
- **Row 95:** a repeat of booking 6, with the email in capital letters (`KWAME.O@example.com`).

| Plan | Price (GHS) | Billing |
| :--- | :--- | :--- |
| `MONTHLY` | 200.00 | per month |
| `CLASS_PACK` | 180.00 | per 10 classes |
| `PAY_AS_YOU_GO` | 25.00 | per class |

---

## 3. Project files

```text
db-fundamentals-a-akoma-fitness-studio/
├── data/                         the original CSV files (unchanged)
├── sql/
│   ├── 01_schema.sql             creates the 12 tables and their rules
│   ├── 02_seed.sql               loads the CSV data
│   └── 03_queries.sql            Q1-Q5 and the rule tests
├── java-dal/
│   ├── pom.xml                   Maven: PostgreSQL driver and JUnit
│   └── src/
│       ├── main/java/com/akomafitness/
│       │   ├── config/DbConfig.java      opens a database connection
│       │   ├── model/Member.java         one member row
│       │   ├── model/Booking.java        one booking row
│       │   ├── dao/MemberDao.java        create, read, update, delete members
│       │   ├── dao/BookingDao.java       create, read, update, cancel bookings (audited)
│       │   └── Main.java                 the demo
│       └── test/java/com/akomafitness/
│           └── AkomaTest.java            5 tests against the real database
├── BUSINESS_QUESTIONS.md
├── MODEL.md
├── erd-conceptual.png
└── logical-erd.png
```

---

## 4. How the Java part works

- **`DbConfig`** opens a connection. The password is read from the `AKOMA_DB_PASSWORD` environment
  variable, so it is never written in the code. `AKOMA_DB_URL` and `AKOMA_DB_USER` are optional
  (defaults: `jdbc:postgresql://localhost:5432/akoma_fitness` and `postgres`).
- **`Member`** and **`Booking`** are simple classes that hold one row each.
- **`MemberDao`**: `create`, `findById`, `findAll`, `updatePhone`, `delete`.
- **`BookingDao`**: `create`, `findById`, `findBySession`, `changeSeat`, `cancel`.
  There is no delete: a booking is cancelled instead (`status = 'CANCELLED'`, `seat_no = NULL`), so the
  seat is freed but the history stays.
- Every query uses `?` placeholders (`PreparedStatement`), never values pasted into the SQL text.
- Every connection, statement and result set is closed automatically with try-with-resources.
- Every booking change is one transaction: `setAutoCommit(false)`, change the booking, write the audit row,
  then `commit()`. If anything fails, `rollback()` undoes both.
- **`Main`** shows member create/read/update/delete, booking create/update/cancel, and a 9th booking in
  the full Strength class being refused by PostgreSQL.

---

## 5. Design decisions

| Problem in the spreadsheets | What the database does | Where |
| :--- | :--- | :--- |
| A class was booked 9 times with only 8 places | Seat numbers 1..capacity, each seat taken once, capacity copied through foreign keys | `sql/01_schema.sql` |
| The same booking appeared twice, with a capital-letter email | Lowercase unique emails, one confirmed booking per member per session | `sql/01_schema.sql` |
| Changing a member's plan lost the old plan | `membership` and `plan_price` keep every period with dates and the `staff_id` who made the change | `sql/01_schema.sql` |
| The export has no booking times and no rooms | `booked_at` and `room_id` may be empty for imported rows; Q4 uses the class date when `booked_at` is empty | `sql/02_seed.sql`, `sql/03_queries.sql` |
| Nobody knew who changed a booking | `audit_log`, written in the same transaction as the change | `BookingDao.java` |

---

## 6. Virtual classes and member notes

**Virtual classes, without rebuilding anything:** `class_session` has a `delivery_mode` column
(`'IN_PERSON'` or `'VIRTUAL'`) and an optional `meeting_url`. A virtual session simply has no room
(`CHECK (delivery_mode = 'IN_PERSON' OR room_id IS NULL)`). All the booking and capacity rules still apply.

**Where the free-form member notes belong:** in this PostgreSQL database, in the `member_note` table
(`MODEL.md` A13). They are short, always read together with the member, and a separate document store
would be a second system to secure and back up. If notes later need varied fields, a `jsonb` column can be
added to `member_note` without a rebuild.

---

## 6a. How the tables were normalized (3NF)

The bookings export repeated the member's name, phone, plan and notes, and the class and trainer, on every
row. Each of those facts now lives in exactly one table, and every other table points to it by its key:

- **member, trainer, class, room, staff, plan**: one row per real thing, stored once.
- **booking** is the bridge between member and class_session (a member books many sessions; a session has
  many members). It only holds what belongs to *this* booking: which seat, its status, when it was made.
- **membership** and **plan_price** exist because a member's plan and a plan's price **change over time**.
  Putting the plan on `member` or the price on `plan` would mean overwriting it, which loses history.
  Each change adds a new row with its dates instead.
- **member_note** holds the free-form notes, so they are not repeated on every booking.
- **The one deliberate copy:** `capacity` is stored on `class`, and copied to `class_session` and `booking`.
  A CHECK can only see its own row, so the booking needs the capacity to test `seat_no <= capacity`.
  The copies are held equal to `class.capacity` by foreign keys with `ON UPDATE CASCADE`, so they can never
  disagree. That makes it a controlled copy, not the kind of redundancy 3NF is meant to remove.

**Foreign-key actions are business rules:** `ON DELETE RESTRICT` everywhere, because deleting a member,
session or plan that has bookings or history would lose that history. The one exception is
`member_note` (`ON DELETE CASCADE`): a note means nothing without its member.

---

## 7. Rule tests

`sql/03_queries.sql` tries eight things that break the rules. Each one must end with an ERROR:

| Test | Rule that stops it |
| :--- | :--- |
| (a) a 9th booking (seat 9) in the full Strength class | `chk_booking_seat_status` |
| (b) a seat that is already taken | `uq_booking_confirmed_seat` |
| (c) pretending the class has capacity 9 | foreign key `fk_booking_session_capacity` |
| (d) Kwame booking the same Pilates class again (CSV row 95) | `uq_booking_confirmed_member_session` |
| (e) an email in capital letters | `CHECK (email = lower(email))` |
| (f) shrinking Strength to 5 seats while 8 are taken | `ON UPDATE CASCADE` + `chk_booking_seat_status` |
| (g) a confirmed booking with no seat number | `chk_booking_seat_status` (`seat_no IS NOT NULL`) |
| (h) a trainer teaching two sessions at the same time | `uq_session_trainer_time` |

After these, a `SELECT` shows that nothing was saved (expected: `8 | f | 1 | 0 | 8 | 20`).
Then three things that must work, each undone with `ROLLBACK` so the data stays the same:
- cancelling a booking frees its seat for someone else;
- changing a price keeps the old price and records who changed it and when (`plan_price.staff_id`,
  `audit_log.changed_at`);
- Q1 shows a session nobody booked (0 booked, 0.0%) and Q3 shows a member who never booked.
  The seed data has no such cases, so the test adds one of each first.

`java-dal/src/test/java/com/akomafitness/AkomaTest.java` has 5 JUnit tests that run against the real
database: a 9th booking is refused, a taken seat is refused, a capital-letter email is refused,
a failed audit row also undoes the booking, and create + cancel write exactly 2 audit rows.

---

## 8. Answers to the business questions

All in `sql/03_queries.sql`. "Today" is 2025-02-28.

| | Question | Result |
| :--- | :--- | :--- |
| **Q1** | How full was each class in February? | 19 sessions. Strength on 2025-02-07 is 100% (8 of 8). `LEFT JOIN` keeps sessions with no bookings. |
| **Q2** | Which trainers are the most booked? | Comfort A. (44), Daniel K. (27), Priscilla O. (20). |
| **Q3** | Which members have stopped coming? | Abena Osei and Kojo Anane: no booking since 2025-01-20. `NOT EXISTS` also finds members who never booked. |
| **Q4** | Kwame's bookings and his plan at the time | PAY_AS_YOU_GO (25.00) from 3 to 7 Feb, MONTHLY (200.00) from 10 Feb. |
| **Q5** | Yaa Boateng's plan on 2025-02-01 | MONTHLY. |

---

## 9. One improvement beyond the brief

`booking.session_id` is a foreign key, and PostgreSQL does not create an index on a foreign key by itself.
Without one, finding one session's bookings (Q1, Q2, `BookingDao.findBySession`, and the cascade when a
class capacity changes) means reading the whole `booking` table. So the schema adds:

```sql
CREATE INDEX idx_booking_session_id ON booking (session_id);
```

**EXPLAIN ANALYZE output (run on the seeded database):**
```sql
EXPLAIN (ANALYZE, BUFFERS) SELECT booking_id, member_id, seat_no, status FROM booking WHERE session_id = 6;
```
```text
                                             QUERY PLAN
-----------------------------------------------------------------------------------------------------
 Seq Scan on booking  (cost=0.00..2.17 rows=8 width=22) (actual time=0.033..0.035 rows=8.00 loops=1)
   Filter: (session_id = 6)
   Rows Removed by Filter: 87
   Buffers: shared hit=1
 Planning:
   Buffers: shared hit=150
 Planning Time: 6.562 ms
 Execution Time: 0.056 ms
(8 rows)
```

The table had 95 rows here (93 loaded plus 2 cancelled bookings from running the demo). That fits in one
page, so PostgreSQL correctly reads the whole table instead of using the index, and the time is tiny either
way. The index starts to matter when there are thousands of bookings.

---

## 10. How to run it

You need PostgreSQL 15 or newer, Java 21 and Maven.

**Step 1: build the database and run the SQL**
```bash
psql -U postgres -c "DROP DATABASE IF EXISTS akoma_fitness" -c "CREATE DATABASE akoma_fitness"
psql -U postgres -d akoma_fitness -v ON_ERROR_STOP=1 -f sql/01_schema.sql
psql -U postgres -d akoma_fitness -v ON_ERROR_STOP=1 -f sql/02_seed.sql
psql -U postgres -d akoma_fitness -f sql/03_queries.sql
```

**Step 2: set your database password for this terminal only** (it is not saved anywhere)

PowerShell (Windows):
```powershell
$env:AKOMA_DB_PASSWORD = Read-Host "Postgres password"
```
bash/zsh (macOS/Linux):
```bash
read -s -p "Postgres password: " AKOMA_DB_PASSWORD; export AKOMA_DB_PASSWORD
```

**Step 3: run the tests and the demo**
```bash
mvn -f java-dal/pom.xml test
mvn -f java-dal/pom.xml compile exec:java
```

If you change `sql/01_schema.sql`, run Step 1 again before running the Java code.
