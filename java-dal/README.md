# Akoma Fitness Studio — Java Data-Access Layer

A small JDBC layer for two tables, `member` and `booking`, plus a demo (`Main.java`) and 5 tests (`AkomaTest.java`).

## Before you start
- Java 21 and Maven
- A PostgreSQL database built with `sql/01_schema.sql` and `sql/02_seed.sql` (see the main README)

## Settings (environment variables)
- `AKOMA_DB_PASSWORD` (**required**): your PostgreSQL password. Set it in your terminal; it is never stored in the code.
- `AKOMA_DB_URL` (optional, default `jdbc:postgresql://localhost:5432/akoma_fitness`)
- `AKOMA_DB_USER` (optional, default `postgres`)

## Run
From the repository root:
```bash
mvn -f java-dal/pom.xml test
mvn -f java-dal/pom.xml compile exec:java
```
