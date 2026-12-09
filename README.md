# Afya Claims Platform

A small health-insurance claims service (facilities, payers and claims, with Kenyan KEPH facility levels) built to show production DevOps practice end to end: a Django and PostgreSQL application, containerised, provisioned on Google Cloud with Terraform, configured with Ansible, delivered by GitHub Actions without stored cloud keys, and monitored with Prometheus, Grafana and alerting to Discord.

Built for the Savannah Informatics DevOps Engineer take-home assessment.

**Live:** [landing page](http://34.35.129.146/) · [application](http://34.35.129.146/app/) · [health check](http://34.35.129.146/healthz)

## Architecture

```mermaid
flowchart LR
    dev["Developer"] -->|pull request| gh["GitHub: CI checks + protected main"]
    gh -->|merge to main| deploy["Deploy workflow"]
    deploy -->|"keyless login (Workload Identity)"| gcp["Google Cloud"]
    deploy -->|"push image tagged with git SHA"| ar["Artifact Registry"]
    deploy -->|"release record"| gcs["Cloud Storage: artifacts"]
    deploy -->|"Ansible over IAP SSH"| vm

    subgraph vm["VM afya-web-1 (africa-south1, static IP)"]
        nginx["Nginx"] --> web["Django + Gunicorn"]
        web --> db[("PostgreSQL")]
        prom["Prometheus"] -->|scrape| web
        prom --> am["Alertmanager"]
        graf["Grafana"] --> prom
    end

    users["Users"] -->|HTTP :80| nginx
    ar -->|"pull by SHA (VM identity)"| web
    am -->|alerts| discord["Discord #alerts"]
```

Everything on the VM except Nginx listens on `127.0.0.1`. SSH is only reachable through Identity-Aware Proxy, and access is granted by IAM roles, not copied keys.

## Assessment map

| Task | Topic | Write-up | Evidence (`docs/evidence/`) |
|---|---|---|---|
| 1 | Version control | [01-version-control.md](docs/tasks/01-version-control.md), [ADR 0001](docs/decisions/0001-trunk-based-development.md) | `task1-*` |
| 2 | Docker | [02-docker.md](docs/tasks/02-docker.md) | `task2-*` |
| 3 | Cloud VM, SSH, firewall, cloud-init, Nginx | [03-cloud-vm.md](docs/tasks/03-cloud-vm.md) | `task3-*` |
| 4 | Cloud storage | [04-cloud-storage.md](docs/tasks/04-cloud-storage.md) | `task4-*` |
| 5 | Infrastructure as Code | [05-infrastructure-as-code.md](docs/tasks/05-infrastructure-as-code.md) | `task5-*` |
| 6 | CI/CD | [06-ci-cd.md](docs/tasks/06-ci-cd.md) | `task6-*` |
| 7 | Monitoring and incident response | [07-sre-monitoring.md](docs/tasks/07-sre-monitoring.md), [runbook](docs/runbooks/incident-response.md), [game day report](docs/incidents/2026-12-08-database-outage-gameday.md) | `task7-*` |
| Bonus | KVM virtual machine | [bonus-kvm.md](docs/tasks/bonus-kvm.md) | `bonus-*`, `ansible-*` |

[AI usage log](docs/AI-USAGE.md) · [AI reflection](docs/AI-REFLECTION.md) · [Time log](docs/TIME-LOG.md)

## Repository layout

| Path | Contents |
|---|---|
| `app/` | Django application, tests, Gunicorn config, pinned dependencies |
| `Dockerfile`, `docker-compose.yml` | Production image and stack (db → migrate → web) |
| `infra/terraform/` | GCP: network, firewall, VM, storage, IAM, registry, CI identity |
| `ansible/` | Roles: `common`, `docker`, `nginx`, `app`, `monitoring`; inventories for KVM and GCP |
| `kvm/` | Scripts to build the local KVM VM with cloud-init |
| `.github/workflows/` | `ci.yml` (every pull request), `deploy.yml` (every merge to `main`) |
| `docs/` | Task write-ups, decisions, runbook, incident report, evidence |

## Security highlights

- No cloud keys stored anywhere: GitHub authenticates with short-lived Workload Identity tokens, limited to this repository's `main` branch.
- No public SSH: port 22 accepts only Google's IAP range, and access is controlled by IAM (OS Login).
- Least privilege: each service account has only the roles it needs, scoped to a single bucket or repository where possible.
- Secrets live in an encrypted Ansible vault; pre-commit hooks and GitHub push protection block secrets from being committed.
- Hardened containers: non-root, read-only filesystem, all Linux capabilities dropped.
- Images are scanned with Trivy and never published with fixable high or critical vulnerabilities.

## Operating the platform

| Task | How |
|---|---|
| Deploy | Merge a pull request into `main`; the Deploy workflow builds, scans, pushes, deploys and smoke-tests |
| Roll back | Automatic if a deploy fails; manually: `gh workflow run Deploy --ref main -f image_sha=<sha>` |
| Configure the server | `cd ansible && ansible-playbook -i inventories/gcp/hosts.yml site.yml -e app_image_tag=$(gcloud storage cat gs://virtual-silo-466315-b2-artifacts/releases/current)` |
| Open the dashboards | `gcloud compute ssh afya-web-1 --zone africa-south1-a --tunnel-through-iap -- -N -L 3000:127.0.0.1:3000 -L 9090:127.0.0.1:9090 -L 9093:127.0.0.1:9093` |
| Respond to an alert | Follow the [runbook](docs/runbooks/incident-response.md) |

## Run locally with Docker

Requirements: Docker with Compose v2.

```bash
cp .env.example .env
# Replace the two placeholders with generated values:
#   python3 -c 'import secrets; print(secrets.token_urlsafe(50))'
docker compose up -d --build
curl -s localhost:8001/healthz        # {"status": "ok", "database": "ok"}
```

| URL | What |
|---|---|
| `http://localhost:8001/app/` | Claims page |
| `http://localhost:8001/app/api/claims/` | JSON API (`?status=submitted\|approved\|rejected`) |
| `http://localhost:8001/app/admin/` | Admin (`docker compose exec web python manage.py createsuperuser`) |
| `http://localhost:8001/healthz` | Health check (200 / 503) |


## Run the tests

```bash
docker compose -f docker-compose.dev.yml up -d   # PostgreSQL on 127.0.0.1:5435
cd app && python3 -m venv .venv && . .venv/bin/activate
pip install --require-hashes -r requirements.txt -r requirements-dev.txt
pytest
```

## Repository conventions

- **Trunk-based development:** short-lived branches → pull request → protected `main`. No direct pushes or force-pushes; every pull request must pass the required checks on an up-to-date branch.
- **Conventional Commits:** `feat:`, `fix:`, `chore:`, `docs:`, `build:`, `ci:`, `test:`.
- **Pre-commit hooks on every commit:** file hygiene, YAML validation, private-key and secret scanning (detect-secrets), Python lint and format (ruff), and a check that vault files are encrypted. Install with `pre-commit install`.
- **No secrets in Git:** configuration comes from environment variables, and `.env.example` lists them with placeholder values only. Deployment secrets live in an encrypted Ansible vault.
- **AI use is declared:** per task, in the [AI usage log](docs/AI-USAGE.md), with a [reflection](docs/AI-REFLECTION.md). Three early commits also carry an `Assisted-by: Claude (Anthropic)` trailer (`git log --grep "Assisted-by"`).
- **Further documentation:** [architecture decisions](docs/decisions/), [design spec and plans](docs/superpowers/), [evidence](docs/evidence/).

## Known limitations and next steps

- HTTP only: there is no domain name yet, so no TLS certificate. With a domain, Nginx would serve HTTPS and `DJANGO_HTTPS=true` would enable secure cookies and HSTS.
- Terraform state is stored locally; it should move to a Cloud Storage backend with locking.
- PostgreSQL runs on the same VM as the application, a single point of failure; production would use a managed database (Cloud SQL) with backups and failover.
- Monitoring runs on the VM it watches, so a full VM outage would not alert; an external uptime check would close this gap.
- The Ansible vault password is a GitHub environment secret; Secret Manager would remove that last stored secret.
