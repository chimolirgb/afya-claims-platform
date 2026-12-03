# Afya Claims Hub — platform

A minimal **provider–payer health claims service** (healthcare facilities submit claims to insurers), built and operated as a small production-style platform on Google Cloud.

> _Afya_ is Swahili for "health".

## What is in this repository

| Area | Tooling | Location |
|---|---|---|
| Application | Python 3.12, Django 5.2 LTS, PostgreSQL 16 | `app/` |
| Containers | Docker (multi-stage, non-root), Docker Compose | `Dockerfile`, `docker-compose.yml` |
| Infrastructure as code | Terraform (GCP: VPC, firewall, static IP, Compute Engine, Cloud Storage, Artifact Registry, Secret Manager) | `infra/` |
| Configuration management | Ansible (hardening, Docker, Nginx reverse proxy, app deploy, monitoring) | `ansible/` |
| CI/CD | GitHub Actions with Workload Identity Federation (no stored cloud keys) | `.github/workflows/` |
| Observability / SRE | Prometheus, Alertmanager, Grafana, exporters; runbook | `ansible/roles/monitoring/`, `docs/runbook.md` |
| Virtualisation (bonus) | KVM / libvirt with cloud-init | `kvm/` |

_Sections are added as each part is delivered._

## Repository conventions

- **Trunk-based development:** short-lived branches → pull request → protected `main` (no direct pushes, no force-pushes).
- **Conventional Commits** (`feat:`, `fix:`, `chore:`, `docs:`, `build:`, `ci:`, `test:`).
- **Pre-commit hooks** run on every commit: file hygiene, YAML validation, private-key and secret scanning (detect-secrets), Python lint/format (ruff). Install with `pre-commit install`.
- **No secrets in Git.** Configuration comes from environment variables; `.env.example` lists them with placeholder values only.
- **AI-assisted work is declared:** commits containing AI-drafted content carry an `Assisted-by: Claude (Anthropic)` trailer (`git log --grep "Assisted-by"`), and per-task usage is logged in [`docs/AI-USAGE.md`](docs/AI-USAGE.md).

## Documentation

- Per-task approach and challenges: [`docs/tasks/`](docs/tasks/)
- Architecture decisions: [`docs/decisions/`](docs/decisions/)
- Evidence (command output, screenshots): [`docs/evidence/`](docs/evidence/)
- Design spec and implementation plans: [`docs/superpowers/`](docs/superpowers/)
- Time log: [`docs/TIME-LOG.md`](docs/TIME-LOG.md)
