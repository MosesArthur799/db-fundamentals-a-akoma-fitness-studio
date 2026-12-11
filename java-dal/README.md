# Akoma Fitness Studio — Java JDBC Data Access Layer

## Prerequisites
- Java 21 (compile with `javac --release 21` or Maven)
- Maven 3.8+ (single source of truth in `pom.xml` for the PostgreSQL JDBC driver and JUnit 5)
- Running PostgreSQL 15+ instance loaded with `sql/01_schema.sql` and `sql/02_seed.sql`

## Configuration (`.env` or Environment Variables)
Copy `.env.example` at the repository root to `.env` (gitignored) and set your credentials, or export them as environment variables:
- `AKOMA_DB_PASSWORD` (**required**): PostgreSQL password for the configured database user
- `AKOMA_DB_URL` (optional, defaults to `jdbc:postgresql://localhost:5432/akoma_fitness`)
- `AKOMA_DB_USER` (optional, defaults to `postgres`)

## Build, Test & Run (Cross-Platform via Maven)
Run from `java-dal/` (or pass `-f java-dal/pom.xml` from the repository root; `DbConfig` checks `.env` and `../.env`):
```bash
mvn test
mvn compile exec:java
```

Direct `javac` compilation (if placing the PostgreSQL JDBC JAR in `java-dal/lib/` locally):
- **PowerShell:** `javac --release 21 -cp "java-dal\lib\*" -d "java-dal\out" (Get-ChildItem -Path "java-dal\src\main\java" -Recurse -Filter "*.java").FullName`
- **POSIX (`bash`/`zsh`):** `javac --release 21 -cp "java-dal/lib/*" -d java-dal/out $(find java-dal/src/main/java -name "*.java")`
