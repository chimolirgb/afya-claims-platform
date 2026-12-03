# Plan 1 — Workstation, Repository, Django App, Docker (Assessment Tasks 1–2)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
> **Execution mode for this project:** guided pair-work. Claude drafts each piece and explains it; the candidate runs every command on their Ubuntu workstation, reads every file, and commits.

**Goal:** Public repo `chimolirgb/afya-claims-platform` containing **Afya Claims Hub**, a tested Django + PostgreSQL provider–payer claims service that builds and runs as a non-root Docker container via Docker Compose.

**Architecture:** Django 5.2 LTS app (`claims`) configured purely by environment variables; PostgreSQL 16 in Compose; gunicorn serves the app; WhiteNoise serves static files. App routes live under `/app/` so Nginx (Plan 3) can serve the Task 3 landing page at `/` with no URL rewriting. `/healthz` and `/metrics` stay at root; `/metrics` will never be exposed publicly by Nginx.

**Tech Stack:** Python 3.12, Django 5.2 LTS, psycopg 3, gunicorn, whitenoise, django-prometheus, pytest + pytest-django, ruff, pre-commit, detect-secrets, Docker + Compose v2.

**Spec:** `docs/superpowers/specs/2026-12-03-devops-assessment-design.md`

## Global Constraints
- No secrets in Git. Only `.env.example` with placeholder values is committed. `detect-secrets` runs in pre-commit.
- Every setting comes from the environment; production refuses to start without `DJANGO_SECRET_KEY` (no insecure fallback when `DJANGO_DEBUG` is false).
- Tests run against PostgreSQL (same engine as production), never SQLite.
- Conventional Commits (`feat:`, `fix:`, `chore:`, `docs:`, `test:`, `build:`, `ci:`). Commits containing AI-drafted content end with trailer `Assisted-by: Claude (Anthropic)`.
- Work on short-lived branches merged to `main` by pull request.
- Never commit the assessment PDF (marked CONFIDENTIAL).

## Review Focus
1. **Database down** → `/healthz` must return HTTP 503 with JSON `{"status": "error", "database": "unreachable"}`, not a 500 traceback (load balancers and blackbox probes depend on it). Test in Task 3.
2. **Missing `DJANGO_SECRET_KEY` with DEBUG off** → app must fail fast with `ImproperlyConfigured`, never boot with a default key. Test in Task 4.
3. **Container running as root** → `docker run --rm <image> id -u` must not print `0`. Verified in Task 5.
4. **Postgres not ready when the app starts** → Compose must gate `web` on the db healthcheck and a one-shot `migrate` service; app must not crash-loop. Verified in Task 5.
5. **Static files under `/app/static/`** → admin CSS must load through gunicorn (WhiteNoise) with `DEBUG=false`. Verified in Task 5.

---

### Task 0: Workstation and accounts

**Files:** none in repo.

- [ ] **Step 1: Confirm accounts** — GCP free trial active, budget alert set (USD 20; 50/90/100%), GitHub account with 2FA on. *(GCP pending — needed by Plan 2.)*
- [x] **Step 2: Install tooling** — done. Ubuntu 24.04.5, Python 3.12.3, git 2.43, Docker 29.10.1 + Compose v5.8.1 (docker group), gcloud 594, Terraform 1.14.4, Ansible 14.7 (core 2.21.7) + ansible-lint 26.11.1 + pre-commit 4.7 + detect-secrets 1.5 via pipx, gh 2.106.
  Workstation findings fixed: Docker apt key moved from legacy `trusted.gpg` to `signed-by` (fingerprint verified); HashiCorp apt repo disabled by release upgrade (Terraform pinned in code instead); VT-x disabled in BIOS (fix before bonus task).
- [x] **Step 3: Verify** — all versions print; `docker run hello-world` works without sudo.
- [ ] **Step 4: Authenticate** — [x] `gh auth login` (account `chimolirgb`, scopes incl. `workflow`); [ ] `gcloud auth login`; [ ] `gcloud auth application-default login` (before Plan 2).
- [x] **Step 5: Start logs** — session start 08:09 EAT, 3 Dec.

### Task 1: Repository skeleton and hygiene (Assessment Task 1 — repo setup)

**Location:** `~/Documents/Savanna/afya-claims-platform` (workspace folder `Savanna/` holds anything that must stay outside the repo).

**Interfaces:**
- Produces: repo `github.com/chimolirgb/afya-claims-platform` (public), default branch `main`, pre-commit hooks every later task relies on.

- [x] **Step 1:** `git init` (default branch `main`).
- [x] **Step 2:** `.gitignore` + `.gitattributes`; verified with `git check-ignore -v` → commit `c60b4a7`.
- [x] **Step 3:** `.pre-commit-config.yaml` (pre-commit-hooks v6.0.0, detect-secrets v1.5.0, ruff v0.17.6 with `ruff-check` + `ruff-format`), `.secrets.baseline`, `pre-commit install`.
- [x] **Step 4:** Fake AWS key commit blocked → `docs/evidence/task1-secret-scan-blocked.txt` → commit `1a6c66f`.
- [x] **Step 5:** `gh repo create ... --public --push`; secret scanning + push protection, Dependabot alerts, merge commits only, delete-branch-on-merge — verified via `gh api`.
- [x] **Step 6:** Ruleset `protect-main` (id 28639674): deletion, non_fast_forward, pull_request (0 approvals, thread resolution required), no bypass actors. Direct push rejected with GH013 → `docs/evidence/task1-direct-push-rejected.txt` (untracked, goes in PR #1).
- [ ] **Step 7: First PR (`docs/project-foundation`)** — add `README.md`, `docs/AI-USAGE.md`, `docs/TIME-LOG.md`, `docs/decisions/0001-trunk-based-single-vm.md`, the spec and this plan, the push-rejected evidence. Open PR with `gh pr create`, merge with `gh pr merge --merge`, `git pull`.
  Verify: PR merged, branch auto-deleted, `git log --oneline --graph` shows the merge commit.

### Task 2: Django project — claims domain (TDD)

**Files:**
- Create: `app/pyproject.toml` (ruff + pytest config), `app/requirements.in`, `app/requirements.txt` (pinned with hashes via `pip-compile --generate-hashes`), `app/requirements-dev.txt`, `app/manage.py`, `app/config/{__init__,settings,urls,wsgi}.py`, `app/claims/{__init__,apps,models,admin,views,api,urls}.py`, `app/claims/migrations/0001_initial.py` (generated), `app/claims/templates/claims/{base,claim_list}.html`, `app/conftest.py`, `app/claims/tests/{__init__,factories,test_models,test_views,test_api}.py`, `docker-compose.dev.yml` (db only, for local tests)

**Interfaces:**
- Produces models in app `claims`:
  - `Facility(name: str unique max 200, county: str max 100, keph_level: int choices 1–6)`; `__str__ -> name`; ordering `["name"]`.
  - `Payer(name: str unique max 200, code: str unique max 20)`; `__str__ -> name`; ordering `["name"]`.
  - `Claim(claim_number: str unique max 30, facility: FK Facility on_delete=PROTECT, payer: FK Payer on_delete=PROTECT, amount_kes: Decimal(12,2) validators MinValueValidator(Decimal("0.01")), status: str choices {"submitted","approved","rejected"} default "submitted", submitted_at: datetime auto_now_add)`; `__str__ -> claim_number`; ordering `["-submitted_at"]`.
- URLs: `claims:list` → `/app/` (HTML), `claims:api-list` → `/app/api/claims/` (JSON, optional `?status=`, max 100 rows), `claims:api-detail` → `/app/api/claims/<claim_number>/`, admin → `/app/admin/`.
- API item shape: `{"claim_number": str, "facility": str, "payer": str, "amount_kes": "1500.00" (string, preserves decimal precision), "status": str, "submitted_at": ISO-8601}`; list shape `{"count": int, "results": [item, ...]}`.

- [ ] **Step 1:** Branch `feat/claims-app`; create `app/.venv`; start local Postgres: `docker compose -f docker-compose.dev.yml up -d db`.
- [ ] **Step 2: Write failing tests** (test data uses invented names, e.g. "Example County Hospital", "Example Health Insurance")
  - `test_models.py::test_claim_str_is_claim_number` — `str(claim) == "CLM-0001"`.
  - `test_models.py::test_amount_must_be_positive` — `amount_kes=Decimal("0")`; `full_clean()` raises `ValidationError`.
  - `test_models.py::test_claim_number_is_unique` — duplicate raises `IntegrityError`.
  - `test_models.py::test_facility_with_claims_cannot_be_deleted` — `facility.delete()` raises `ProtectedError` (financial records must not vanish).
  - `test_views.py::test_claims_page_lists_claims` — GET `/app/` → 200, contains `"CLM-0001"`.
  - `test_api.py::test_api_list_returns_claims` — 200, `count == 2`, item keys exactly as shape above, `amount_kes == "1500.00"`.
  - `test_api.py::test_api_filters_by_status` — `?status=approved` → only approved claims.
  - `test_api.py::test_api_invalid_status_returns_400` — `?status=paid` → 400 `{"error": "invalid status"}`.
  - `test_api.py::test_api_detail_missing_returns_404` — 404 JSON `{"error": "not found"}`.
- [ ] **Step 3:** `pytest` → Expected: FAIL (no module `claims`).
- [ ] **Step 4:** Implement project, models, admin (list_display, list_filter by status/payer), HTML list view, JSON API views; `makemigrations`.
- [ ] **Step 5:** `pytest -v` → Expected: 9 passed.
- [ ] **Step 6: Commit** in logical steps, e.g. `feat(app): scaffold Django project`, `feat(claims): add Facility, Payer and Claim models`, `feat(claims): add claims page and read-only JSON API`.

### Task 3: Health and metrics endpoints

**Files:**
- Create: `app/claims/health.py`, `app/claims/tests/test_health.py`
- Modify: `app/config/urls.py`, `app/config/settings.py` (add `django_prometheus` app + middleware first/last)

**Interfaces:**
- Produces: `GET /healthz` → 200 `{"status": "ok", "database": "ok"}` | 503 `{"status": "error", "database": "unreachable"}`; `GET /metrics` → Prometheus text format. Consumed by Docker HEALTHCHECK (Task 5), blackbox exporter and Prometheus (Plan 5), CI smoke test (Plan 4).

- [ ] **Step 1: Failing tests**
  - `test_healthz_ok` — 200 and JSON as above.
  - `test_healthz_db_down_returns_503` — patch `django.db.connection.cursor` to raise `OperationalError`; assert 503 and JSON as above.
  - `test_metrics_exposed` — GET `/metrics` → 200, body contains `django_http_requests_total`.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement `healthz(request) -> JsonResponse` (runs `SELECT 1`). **Step 4:** Run → 12 passed.
- [ ] **Step 5: Commit** `feat(app): add /healthz DB check and Prometheus /metrics`.

### Task 4: Environment-driven, production-safe settings

**Files:**
- Create: `app/config/env.py`, `app/config/tests/test_env.py` (+ `__init__.py`)
- Modify: `app/config/settings.py`, `.env.example`

**Interfaces:**
- Produces: `env_str(name: str, default: str | None = None, *, required: bool = False) -> str`, `env_bool(name: str, default: bool = False) -> bool` (true for `1,true,yes,on`, case-insensitive), `env_list(name: str, default: str = "") -> list[str]` (comma-split, stripped, empties dropped). Raise `django.core.exceptions.ImproperlyConfigured` when required and missing.
- Env vars (document all in `.env.example`): `DJANGO_DEBUG`, `DJANGO_SECRET_KEY`, `DJANGO_ALLOWED_HOSTS`, `DJANGO_CSRF_TRUSTED_ORIGINS`, `POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`.

- [ ] **Step 1: Failing tests** — `test_env_bool_truthy_values`, `test_env_list_strips_and_drops_empty` (`" a, ,b "` → `["a","b"]`), `test_env_str_required_missing_raises`, `test_env_str_returns_default`.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement; wire settings: `SECRET_KEY = env_str("DJANGO_SECRET_KEY", required=not DEBUG)` (dev-only fallback when DEBUG), `STATIC_URL="/app/static/"`, `STATIC_ROOT`, WhiteNoise middleware, `SECURE_CONTENT_TYPE_NOSNIFF`, `X_FRAME_OPTIONS="DENY"`, `SESSION/CSRF_COOKIE_HTTPONLY`, JSON logging to stdout. **Step 4:** Run → 16 passed.
- [ ] **Step 5: Verify fail-fast** — `DJANGO_DEBUG=false python manage.py check` with no secret → Expected: `ImproperlyConfigured`. Save output to `docs/evidence/task1-failfast.txt`.
- [ ] **Step 6: Commit** `feat(config): load settings from environment and fail fast in production`. Open PR `feat/django-app` → `main`, merge.

### Task 5: Containerise (Assessment Task 2)

**Files:**
- Create: `Dockerfile`, `.dockerignore`, `docker-compose.yml`, `app/gunicorn.conf.py`
- Modify: `README.md` (run instructions)

**Interfaces:**
- Consumes: `/healthz` (Task 3), env vars (Task 4).
- Produces: image `afya-claims:<tag>` listening on `8000`, running as UID `10001`; Compose services `db` (postgres:16-alpine, named volume `pgdata`, `pg_isready` healthcheck), `migrate` (one-shot `python manage.py migrate --noinput`), `web` (depends on `db: service_healthy` and `migrate: service_completed_successfully`, port `8000:8000`). Plan 3's Ansible reuses this compose file.

- [ ] **Step 1:** Branch `feat/docker`. Write Dockerfile: stage `builder` (python:3.12-slim, build wheels from `requirements.txt`); stage `runtime` (python:3.12-slim, install wheels only, `collectstatic` at build, create user `app` UID 10001, `USER app`, `EXPOSE 8000`, `HEALTHCHECK` hitting `http://127.0.0.1:8000/healthz` with Python stdlib — no curl in image, `CMD gunicorn -c gunicorn.conf.py config.wsgi`). Pin base image tag.
- [ ] **Step 2:** `docker compose build` → Expected: success.
- [ ] **Step 3:** `cp .env.example .env` (fill local values) → `docker compose up -d` → `docker compose ps`
  Expected: `db` healthy, `migrate` exited 0, `web` healthy.
- [ ] **Step 4: Verify the Review Focus items**
  - `curl -s localhost:8000/healthz` → `{"status": "ok", "database": "ok"}`
  - `curl -sI localhost:8000/app/static/admin/css/base.css` → `200`
  - `docker compose exec web id -u` → `10001`
  - `docker compose stop db; sleep 5; curl -si localhost:8000/healthz | head -1` → `HTTP/1.1 503`; then `docker compose start db`.
  - `docker image ls afya-claims` → note size (target < 200 MB).
  Save outputs to `docs/evidence/task2-*.txt`.
- [ ] **Step 5 (optional, recommended):** `trivy image afya-claims:local` — record HIGH/CRITICAL count; fix base-image issues if any.
- [ ] **Step 6: Commit** `build: add multi-stage Dockerfile and Compose stack`. PR → merge.

### Task 6: Defend-it checkpoint (candidate-owned)

**Files:**
- Create (candidate writes, own words): `docs/tasks/01-version-control.md`, `docs/tasks/02-docker.md`
- Modify: `docs/AI-USAGE.md`, `docs/TIME-LOG.md`

- [ ] **Step 1:** Claude asks "what breaks if we remove…" for: `USER app`, `.dockerignore`, `HEALTHCHECK`, `depends_on: condition`, the `migrate` service, WhiteNoise middleware, `required=not DEBUG`, `detect-secrets` hook. Candidate answers; at least three are tested live.
- [ ] **Step 2:** Candidate writes both task docs (approach, decisions, challenges). Claude reviews only for technical accuracy.
- [ ] **Step 3:** Candidate fills AI-USAGE entries for Tasks 1–2 and today's time.
- [ ] **Step 4: Commit** `docs: document tasks 1 and 2` (no Assisted-by trailer — candidate-written).

---

## Roadmap (each written in full on its day)
- **Plan 2 (Fri 4 Dec):** `infra/bootstrap` (state bucket, Workload Identity Federation, CI service account) and `infra/terraform` (VPC, subnet, firewall, static IP, VM + cloud-init Nginx landing page, assets/artifacts buckets, Artifact Registry, Secret Manager containers) → Assessment Tasks 3, 4, 5.
- **Plan 3 (Sat 5 Dec):** Ansible over IAP: roles `common` (hardening, unattended upgrades), `docker`, `nginx` (reverse proxy `/app/`, deny `/metrics`), `app` (compose deploy, secrets from Secret Manager).
- **Plan 4 (Sun 6 Dec):** GitHub Actions `ci.yml` + `deploy.yml` with WIF, Artifact Registry, GCS artifacts, smoke test, rollback → Assessment Task 6.
- **Plan 5 (Mon 7 Dec):** Ansible `monitoring` role, SLOs, alert rules, notifications, game day; candidate writes runbook → Assessment Task 7.
- **Plan 6 (Tue 8–Wed 9 Dec):** KVM bonus, full destroy/recreate test, candidate docs + AI reflection, mock defence, submit.
