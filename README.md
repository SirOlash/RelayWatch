# RelayWatch

RelayWatch backend using Java 21 and Spring Boot 4.1.2.

## Prerequisites

- JDK 21, with `JAVA_HOME` pointing to it and its `bin` directory on `PATH` in the terminal running Maven.
- Docker Desktop with its engine running.
- Internet access for the initial download of Maven and dependencies.

The Maven Wrapper is included, so a separate Maven installation is unnecessary. Run the commands below from the repository root in Windows PowerShell.

## Start the local database

On first setup, copy the example configuration:

```powershell
Copy-Item .env.example .env
```

Set a non-empty `POSTGRES_PASSWORD` in `.env`. Keep that file private; Git ignores it. Docker Compose uses it to configure PostgreSQL, and Spring Boot reads it when started from the repository root.

The example uses port `5433` on your computer. If you change that port in `compose.yaml`, update `DB_URL` in `.env` to match.

```powershell
docker compose up -d
docker compose ps
```

Wait until the PostgreSQL container shows `(healthy)`. Its data persists in the `postgres_data` Docker volume.

## Run locally

With the database healthy:

```powershell
.\mvnw.cmd spring-boot:run
```

The application starts on port 8080. Stop it with Ctrl + C.

## Run tests

Keep the database running, then run:

```powershell
.\mvnw.cmd test
```

The application-context test connects to PostgreSQL and starts Flyway.

## Check Flyway

Flyway looks for SQL migrations in `src/main/resources/db/migration`. Name future files `V1__description.sql`, `V2__description.sql`, and so on. It records applied migrations in `flyway_schema_history`.

This setup contains no SQL migrations yet, so a `No migrations found` log message is expected. After running the application or tests, you can check that Flyway created its history table:

```powershell
docker compose exec postgres psql -U relaywatch -d relaywatch -c "SELECT to_regclass('public.flyway_schema_history');"
```

The result should contain `flyway_schema_history`.

## Check health

With the application running, open another PowerShell terminal:

```powershell
Invoke-RestMethod -Uri 'http://localhost:8080/actuator/health' |
  Select-Object -ExpandProperty status
```

Expected output: `UP`.

## Stop the local database

```powershell
docker compose down
```

This stops the container and preserves its data volume.
