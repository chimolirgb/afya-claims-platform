# Task 2: Containerization with Docker

## Approach
<!-- 3-6 bullets in your own words: the app, multi-stage image, non-root, Compose start-up order, hardening -->
- The app: Afya Claims Hub, a Django + PostgreSQL provider–payer claims service with a page, a read-only JSON API, `/healthz` and `/metrics`.
- Multi-stage image: dependencies installed in a builder stage, only the finished virtualenv copied to the runtime stage, keeping the image small (181 MB) and free of build leftovers.
- Non-root: the app runs as UID 10001 and cannot modify its own code.
- Compose start-up order: database healthy → migrations complete → web starts.
- Hardening: read-only filesystem, all Linux capabilities dropped, database not published to the host, web bound to 127.0.0.1.
- [optional] Build once, promote many: the image will be tagged with the git SHA and promoted unchanged (Task 6).

## Challenges
<!-- What went wrong and how you solved it. One bullet each. -->
- Ports 5432–5434 and 8000 were already used by my other projects; I made host ports configurable (`DEV_DB_PORT`, `APP_PORT`) instead of stopping other services.
- Reading the migration SQL showed the KEPH level (1–6) was only checked by Django, not the database; I wrote a failing test, added a CHECK constraint and regenerated the migration.
- A paste put shell syntax into `models.py`; the syntax check passed but the code failed at runtime, which showed me why tests and linting are needed on top of syntax checks.
- Ruff reformatted Django's generated files and blocked commits; I ran the hooks on all files first, then committed.
- The outage test showed the first request per worker failing after a database restart (stale persistent connection); fixed with `CONN_HEALTH_CHECKS` and re-verified with the same test.

## Evidence
- App tests (PostgreSQL): [task2-app-tests-passed.txt](../evidence/task2-app-tests-passed.txt)
- Container verification and outage test, before and after the fix: [task2-docker-verification.txt](../evidence/task2-docker-verification.txt)
- Fail-fast without secret key: [task4-failfast-without-secret.txt](../evidence/task4-failfast-without-secret.txt)
- Django deployment audit: [task4-check-deploy.txt](../evidence/task4-check-deploy.txt)

## What I'd do next / in production
<!-- e.g. TLS, image scanning in CI, pinning by digest -->
-TLS on Nginx and DJANGO_HTTPS=true
Managed database (Cloud SQL) with automated backups
Run migrations as a separate, approved pipeline step
