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

## Workspace schema and Flyway

Flyway applies `V1__create_workspace_schema.sql` and then `V2__add_local_auth_schema.sql` from `src/main/resources/db/migration` when the application or tests start. It records versions `1` and `2` in `flyway_schema_history`. Name later migrations `V3__description.sql`, `V4__description.sql`, and so on.

`app_users` stores individual accounts, `organizations` stores workspaces, and `organization_members` links users to the organizations they belong to. A separate membership table allows one user to belong to multiple organizations. IDs are UUIDs, and timestamps use PostgreSQL `TIMESTAMPTZ`.

The database rejects blank names, emails containing whitespace, emails that differ only by case, duplicate memberships, missing user or organization references, and roles other than `OWNER` or `MEMBER`. Organization names are not globally unique. The unique membership constraint supports lookups by user; a separate index supports lookups by organization.

Both membership foreign keys use `ON DELETE RESTRICT`: a referenced user or organization cannot be deleted until its memberships are handled explicitly. The `updated_at` default applies on insert; future application code must set it on updates. Registration will later create a personal workspace and `OWNER` membership in one transaction. The database cannot guarantee that every organization retains an `OWNER`; future application logic must enforce that rule, including when memberships are removed.

V2 adds nullable `app_users.email_verified_at`. `NULL` means the email has not been verified; a timestamp records when verification occurred. `user_password_credentials.user_id` is both a primary key and a foreign key to `app_users.id`. This permits at most one local-password credential per user, while allowing a future OAuth-only user to have none. `ON DELETE RESTRICT` requires the credential to be handled before its user is deleted.

`password_hash` is intended to contain a secure hash, never a plaintext password. The database rejects blank values but cannot prove that a value is a hash. Future application code must hash passwords before saving them, update `password_updated_at` when passwords change, and manage email verification, password resets, and sessions.

### Verify locally

With the Compose database healthy, use a new PowerShell terminal to create a separate test database. These commands use the username and port from `.env.example`; adjust them if your setup differs.

```powershell
$verifyDb = 'relaywatch_schema_verify_' + [guid]::NewGuid().ToString('N').Substring(0, 8)
docker compose exec postgres createdb -U relaywatch $verifyDb
$env:DB_URL = "jdbc:postgresql://127.0.0.1:5433/$verifyDb"
.\mvnw.cmd test
docker compose exec postgres psql -U relaywatch -d $verifyDb -c "SELECT version, description, success FROM flyway_schema_history;"
docker compose exec postgres psql -U relaywatch -d $verifyDb -c '\d app_users'
docker compose exec postgres psql -U relaywatch -d $verifyDb -c '\d organizations'
docker compose exec postgres psql -U relaywatch -d $verifyDb -c '\d organization_members'
docker compose exec postgres psql -U relaywatch -d $verifyDb -c '\d user_password_credentials'
```

The test should pass, Flyway history should show successful versions `1` and `2`, and `\d` should show the tables, indexes, and constraints. To check rejected values, open `psql`:

```powershell
docker compose exec postgres psql -U relaywatch -d $verifyDb
```

Run these SQL statements one at a time. The first four create test data; each remaining statement should fail with a constraint error:

```sql
INSERT INTO app_users (id, email, display_name) VALUES ('11111111-1111-1111-1111-111111111111', 'Case@Test.example', 'Test User');
INSERT INTO organizations (id, name) VALUES ('22222222-2222-2222-2222-222222222222', 'Test Org');
INSERT INTO organizations (id, name) VALUES ('33333333-3333-3333-3333-333333333333', 'Test Org');
INSERT INTO organization_members (user_id, organization_id, role) VALUES ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'OWNER');

INSERT INTO app_users (email, display_name) VALUES ('case@test.example', 'Duplicate');
INSERT INTO organization_members (user_id, organization_id, role) VALUES ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'MEMBER');
INSERT INTO organization_members (user_id, organization_id, role) VALUES ('44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 'OWNER');
INSERT INTO organization_members (user_id, organization_id, role) VALUES ('11111111-1111-1111-1111-111111111111', '55555555-5555-5555-5555-555555555555', 'OWNER');
INSERT INTO organization_members (user_id, organization_id, role) VALUES ('11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333333', 'ADMIN');
DELETE FROM organizations WHERE id = '22222222-2222-2222-2222-222222222222';
```

Type `\q` to leave `psql`, then remove the temporary database:

```powershell
Remove-Item Env:DB_URL
docker compose exec postgres dropdb -U relaywatch $verifyDb
```

The existing application-context test checks startup and migration. Registration and the “at least one OWNER” rule remain for later work.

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
