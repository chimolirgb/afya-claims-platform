# Design: Savannah Informatics DevOps Take-Home (2026)

> Drafted with Claude (Superpowers "brainstorming" step) from a planning discussion; reviewed and approved by the candidate. Declared in `docs/AI-USAGE.md`.

## 1. Intent

Pass a senior-level DevOps take-home by submitting a **small, coherent, production-minded system** the candidate can defend line by line. The assessment explicitly scores *steering* AI, not volume: "A smaller submission you fully understand will score higher than a larger one you cannot defend."

Domain: the sample app, **Afya Claims Hub**, is a minimal provider–payer health claims service (facilities submit claims to payers), mirroring the employer's business of connecting healthcare providers and insurers. Repository: `github.com/chimolirgb/afya-claims-platform` (public; named after the system, contains no assessment text).

Secondary intent: align with the job description's real stack — **Python/Django, PostgreSQL, Nginx reverse proxy, Terraform, Ansible (a MUST), GCP, GitHub Actions, Prometheus/Grafana, RCAs**.

Deadline: **Wed 9 Dec 2026, 17:00 EAT**. Target submission: 9 Dec, 12:00.

## 2. Goals, non-goals, anti-goals

**Goals**
- All 7 tasks + bonus delivered, each with evidence (command output / screenshots) in `docs/evidence/`.
- Whole environment reproducible: `terraform apply` → `ansible-playbook site.yml` → working system. Proven by one full destroy/recreate before submission.
- Security by default, explainable rule-by-rule.
- Per-task AI usage declared as we go; honest time log.

**Non-goals** (documented as "production next steps" instead)
- Kubernetes/GKE, high availability, a second (staging) VM, Cloud SQL, custom domain, write endpoints/authentication on the API.
- Required PR approvals (solo developer cannot approve own PR; `main` is protected by required CI checks instead — documented).

**Anti-goals** (failure even if it "works")
- Any line the candidate cannot explain, or say what breaks if removed.
- Service-account JSON keys anywhere; SSH open to `0.0.0.0/0`; the VM running as the default Compute Engine service account (it has project Editor).
- Secrets in Git, in Terraform state, or pasted into an AI tool.
- AI-written approach/challenges docs, incident runbook, or AI reflection answers (assessment forbids it).

## 3. Constraints
- Cloud: **GCP**. Candidate workstation: **Ubuntu** (KVM bonus is native).
- Candidate is new to Terraform and Ansible, experienced with GitHub → learn-by-building, every `plan` explained.
- Cost: keep under a few USD for the week; billing budget alert set on day 0; destroy when idle.

## 4. Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| A | **Single VM**: Nginx on host, app + Postgres in Docker Compose on a persistent disk, monitoring on the same VM | Cheap, few moving parts, easy to defend. Single point of failure. | **Chosen** |
| B | VM for app + **Cloud SQL** for Postgres | More "cloud-first", but private networking + proxy + cost, heavy for a Terraform beginner | Documented as production design |
| C | Cloud Run + Cloud SQL | Fails Task 3/6 (must deploy to the Task 3 VM) | Rejected |

Task 3 vs Task 5: build the VM **directly in Terraform** (one codebase satisfies both); use `gcloud compute ...` commands after each apply to inspect what Terraform created, so the candidate understands the underlying resources. *(Claude's call; candidate may override.)*

## 5. Architecture

```
 Developer ──git push──▶ GitHub ──Actions (OIDC / Workload Identity Federation, no keys)──┐
                                                                                         ▼
                         Artifact Registry (images)    GCS: artifacts bucket (release bundles)
                                                                                         │
                                       ansible-playbook over IAP SSH tunnel ◀────────────┘
                                                     │
 Internet ──HTTP :80──▶ [static IP] GCE VM (Ubuntu 24.04, e2-medium, custom service account)
                          ├─ Nginx (host)   /  → custom landing page   /app/ → gunicorn
                          ├─ Docker Compose: django+gunicorn, postgres (volume on persistent disk)
                          └─ Monitoring (localhost only): prometheus, alertmanager, grafana,
                             node-exporter, blackbox-exporter, postgres-exporter
 Admin ──IAP tunnel──▶ SSH :22, Grafana :3000, Prometheus :9090 (never public)
```

### Responsibility boundaries (key defensible decision)
- **Terraform**: creates infrastructure (network, firewall, IP, VM, buckets, IAM, registry). Nothing inside the OS.
- **cloud-init**: first boot only — base packages, Nginx + custom landing page, Python for Ansible. Runs once; not config management.
- **Ansible**: idempotent configuration of everything in the OS (hardening, Docker, Nginx reverse proxy, app deploy, monitoring stack). Re-runnable at any time.
- **GitHub Actions**: orchestrates test → build → publish → `ansible-playbook deploy.yml`.

## 6. Per-task design

**Task 1 – Version control.** Django 5.2 LTS + PostgreSQL "Afya Claims Hub". Models: `Facility` (provider: name, county, KEPH level 1–6), `Payer` (insurer: name, code), `Claim` (claim_number, facility, payer, amount_kes, status submitted/approved/rejected). Server-rendered claims pages; read-only JSON REST API under `/app/api/claims/` (plain Django `JsonResponse`; DRF deliberately not added for two read-only endpoints); Django admin for data entry; `/healthz` (checks DB); `/metrics` via `django-prometheus`. Tests with pytest against PostgreSQL. Config only via environment variables (12-factor). Repo hygiene: `.gitignore`, `.gitattributes` (LF), `.env.example` (no real values), README, Conventional Commits, `pre-commit` (file hygiene, detect-secrets, ruff). GitHub: secret scanning + push protection, Dependabot alerts, ruleset `protect-main` (PR required, no force-push/deletion, no bypass actors), merge commits only, auto-delete merged branches. AI-assisted commits carry an `Assisted-by: Claude (Anthropic)` trailer so declaration is auditable in history.

**Branching model.** Trunk-based: short-lived feature branches → PR → protected `main`. No long-lived `staging` branch: environments are deployment targets, not branches; the same image (tagged with the git SHA) is built once and promoted. Staging-style verification happens in CI (ephemeral Compose stack + smoke test) and via a manual approval gate before production.

**Task 2 – Docker.** Multi-stage Dockerfile (builder installs wheels; slim runtime), non-root user, `EXPOSE 8000`, `HEALTHCHECK`, gunicorn entrypoint, migrations as a separate one-shot step (not on every container start). `docker-compose.yml`: app + postgres:16 with named volume and healthcheck-based `depends_on`. `.dockerignore`. Image scanned with Trivy in CI.

**Task 3 & 5 – Infra (Terraform).** Layout:
- `infra/bootstrap/` (local state, run once): state bucket (versioned), Workload Identity pool/provider restricted to this GitHub repo, CI service account.
- `infra/terraform/`: GCS backend; `network.tf` (custom VPC, one subnet, no auto subnets), `firewall.tf` (HTTP 80 from anywhere to tag `web`; SSH 22 only from IAP range `35.235.240.0/20` to tag `ssh`; default deny otherwise), `compute.tf` (reserved static external IP, Ubuntu 24.04 VM, dedicated VM service account, Shielded VM, OS Login enabled, `user-data` = `cloud-init.yaml`), `storage.tf`, `registry.tf`, `iam.tf`, `secrets.tf` (secret *containers* only — values added by hand so they never enter state), `variables.tf`, `outputs.tf`.
- Dependencies: implicit references (subnet → VPC, VM → subnet/IP/SA) preferred over `depends_on`; explained in docs.
- Region `africa-south1` (closest to Nairobi) if E2 is available, else `europe-west1` — verified at setup.

**Task 4 – Storage.** Bucket `<project>-assets`: uniform bucket-level access, public access prevention enforced, versioning, lifecycle rule. Upload a file with `gcloud storage cp`; grant `roles/storage.objectViewer` to the VM service account only; retrieve from the VM via CLI; demonstrate a time-limited signed URL; demonstrate that anonymous access is denied (403). Separate `<project>-artifacts` bucket for CI.

**Task 6 – CI/CD (GitHub Actions).**
- `ci.yml` (PRs, never deploys): ruff, pytest against a Postgres service container, docker build, Trivy scan, ephemeral Compose stack + `/healthz` smoke test, `terraform fmt/validate`, `ansible-lint`. Becomes a required status check on `protect-main`.
- `deploy.yml` (push to main): auth via Workload Identity Federation → build & push image tagged with git SHA to Artifact Registry → upload release bundle + manifest to artifacts bucket → approval via GitHub `production` environment → `ansible-playbook deploy.yml -e image_tag=<sha>` over IAP → smoke test `/healthz` → automatic rollback to previous tag on failure.
- `workflow_dispatch` input `image_tag` on `deploy.yml` for manual redeploy/rollback of any previous SHA (used in incident response).
- CI service account gets only: Artifact Registry writer, objectCreator on artifacts bucket, IAP tunnel user, OS Login, compute viewer.

**Task 7 – SRE.** Ansible `monitoring` role deploys Prometheus, Alertmanager, Grafana (provisioned datasource + dashboard as code), node-exporter, blackbox-exporter, postgres-exporter — all bound to localhost.
- SLOs: availability 99.5% of `/healthz` probes over 7 days; p95 latency < 500 ms.
- Alerts: AppDown (probe failing 2m), High5xxRatio (>5% for 5m), HighLatencyP95, PostgresDown, DiskSpaceLow (<15%), HighMemory, InstanceDown. Each alert has a `runbook_url` annotation.
- Notifications: Alertmanager → a webhook/email channel (choice made at Task 7).
- **Game day**: deliberately stop the DB, fill disk, kill the app; record alert → response → recovery timings as evidence.
- `docs/runbook.md` and incident response procedure: **written by the candidate**.

**Bonus – KVM.** On the Ubuntu workstation: verify `kvm-ok`; `virt-install` an Ubuntu cloud image with a cloud-init seed (SSH key, user); 2 vCPU / 2 GB / 20 GB qcow2 (thin-provisioned) on default NAT network; SSH in; show virtio drivers, snapshot, `virsh dominfo`. Scripted in `kvm/`.

## 7. How the candidate stays able to defend everything

Per-task loop:
1. **Concept brief**: what and why, before any code.
2. **Small scaffold**: Claude generates in small pieces; non-obvious lines carry *why* comments.
3. **Candidate runs it**; output saved as evidence.
4. **"What breaks if removed?" drill**: for each key line, predict, then test on a few.
5. **Commit** with descriptive message (+ `Assisted-by` trailer where applicable).
6. **Candidate writes** that task's approach/challenges section in their own words; Claude only checks technical accuracy.
7. **Log** AI usage and time in `docs/AI-USAGE.md` and `docs/TIME-LOG.md`.

Final day: mock defence — Claude interviews the candidate on every file.

## 8. Repository layout
```
app/                 Django project + tests
Dockerfile, docker-compose.yml, .dockerignore
infra/bootstrap/     infra/terraform/   (cloud-init.yaml lives here)
ansible/             inventory/, roles/{common,docker,nginx,app,monitoring}, site.yml, deploy.yml
.github/workflows/   ci.yml, deploy.yml
kvm/                 bonus scripts
docs/                tasks/0N-*.md (candidate-written), runbook.md (candidate-written),
                     AI-REFLECTION.md (candidate-written), AI-USAGE.md, TIME-LOG.md,
                     decisions/ (short ADRs), evidence/, superpowers/specs|plans
```

## 9. Schedule
| Day | Work |
|---|---|
| Thu 3 Dec | Setup (GCP, budget, tools, repo) + Task 1 + Task 2 |
| Fri 4 Dec | Bootstrap + Terraform (Tasks 3, 5, 4) |
| Sat 5 Dec | Ansible roles, first manual deploy |
| Sun 6 Dec | Task 6 pipeline |
| Mon 7 Dec | Task 7 monitoring, alerts, game day, runbook |
| Tue 8 Dec | Bonus KVM, destroy/recreate test, docs, reflection |
| Wed 9 Dec | Mock defence, fixes, submit by 12:00 |

## 10. Left to the builder / decided later
- Alert notification channel (Task 7).
- Optional stretch if ahead of schedule: HTTPS via Let's Encrypt on an `sslip.io` hostname for the static IP; Sentry integration.
- Exact package versions (pin latest stable at build time).
