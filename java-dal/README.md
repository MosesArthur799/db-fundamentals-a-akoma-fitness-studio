# Akoma Fitness Studio — Java JDBC Data Access Layer

## Prerequisites
- Java 21 (compile with `javac --release 21`)
- PostgreSQL JDBC driver (single source of truth in `java-dal/pom.xml`, bundled under `java-dal/lib/`)
- Running PostgreSQL instance loaded with `sql/01_schema.sql` and `sql/02_seed.sql`

## Configuration (`.env` or Environment Variables)
Copy `.env.example` at the repository root to `.env` (gitignored) and set your credentials, or export them as environment variables:
- `AKOMA_DB_PASSWORD` (**required**): PostgreSQL password for the configured database user
- `AKOMA_DB_URL` (optional, defaults to `jdbc:postgresql://localhost:5432/akoma_fitness`)
- `AKOMA_DB_USER` (optional, defaults to `postgres`)

## Compile, Test & Run (Windows PowerShell)
Run from the repository root (or from `java-dal/`; `DbConfig` checks `.env` and `../.env`):
```powershell
New-Item -ItemType Directory -Force -Path "java-dal\out" | Out-Null
javac --release 21 -cp "java-dal\lib\*" -d "java-dal\out" (Get-ChildItem -Path "java-dal\src\main\java" -Recurse -Filter "*.java").FullName
java -cp "java-dal\lib\*;java-dal\out" com.akomafitness.Main
```

With Maven installed, run the JUnit 5 suite from `java-dal/`:
```powershell
mvn test
```
