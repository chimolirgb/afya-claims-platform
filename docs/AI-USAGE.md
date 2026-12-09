# AI usage log

**Tool:** Claude (Anthropic), used through the Claude app with the Superpowers workflow (brainstorming → written design → written plan → guided task-by-task execution with verification).





## Planning
- **AI did:** mapped the job description's stack onto the assessment tasks; proposed architecture options (single VM, Cloud SQL, Cloud Run); drafted the design doc and Plan 1; researched the company to choose an app domain (provider–payer claims).
- **I decided and verified:** chose GCP, Python/Django, Terraform + Ansible and the week plan; challenged the branching model (staging branch? what does CI/CD deploy to?), which led to trunk-based development with an approval gate and automatic rollback; chose to paste files myself rather than let AI write to my disk.

## Workstation setup
- **AI did:** generated install commands (pipx tools, GitHub CLI apt repo) and explained `signed-by` key pinning.
- **I decided and verified:** ran diagnostics that found three issues (VT-x disabled in BIOS, Docker's apt key in the legacy global keyring, HashiCorp repo disabled by the OS upgrade); verified Docker's key fingerprint before trusting it; listed the keyring before deleting anything.

## Task 1: Version control
- **AI did:** generated `.gitignore`, `.gitattributes`, the pre-commit config, GitHub security and merge-setting commands, the branch ruleset JSON, the README, doc templates and ADR 0001.
- **I decided and verified:** tested every guardrail by trying to break it (dummy files against `.gitignore`, a fake AWS key against detect-secrets, a `--no-verify` push against the ruleset); the `.gitignore` test caught that the file had not been saved; diagnosed network failures layer by layer (DNS → HTTPS → endpoint) instead of retrying blindly.
- **Where AI was wrong:** a verification command used a field `gh repo view` does not support (`securityAndAnalysis`); the pre-commit config used the deprecated `ruff` hook ID; the README referenced `.env.example` before it existed.

## Task 2: Docker
- **AI did:** generated the Django app, models, API, health check, tests, multi-stage Dockerfile, Compose stack, Gunicorn config and hash-pinned dependencies.
- **I decided and verified:** ran the tests and container checks; resolved port clashes with configurable ports; read `sqlmigrate` output and found the KEPH level rule was missing at database level; ran an outage test that exposed stale database connections after a restart.
- **Where AI was wrong:** model validators alone did not enforce the KEPH rule in PostgreSQL (fixed with a `CheckConstraint`); the first settings lacked `CONN_HEALTH_CHECKS`, so the app kept dead connections after a database restart; the base image needed an OS update layer to clear Trivy findings.

## Task 3: Cloud VM
- **AI did:** designed the custom VPC, tag-based firewall, IAP + OS Login access and cloud-init; drafted the Terraform, the GCP Ansible inventory and fixes for each problem found.
- **I decided and verified:** ran every apply and playbook; asked the project owner for access rather than using anyone else's account; captured evidence; proved the Nginx issue with 404 → reload → 200 before accepting a fix.
- **Where AI was wrong:** roles were designed without `flush_handlers`, so a failed run left Nginx config written but not live; the default SSH timeout was too short for IAP; the default public host was wrong on GCP (internal IP), causing `DisallowedHost`; a first diagnosis (leftover cloud-init config) was wrong and disproved by evidence; a troubleshooting command piped output and hid interactive prompts.

## Task 4: Cloud storage
- **AI did:** drafted the bucket Terraform (uniform access, public access prevention, versioning, lifecycle) and the CLI demo script.
- **I decided and verified:** ran the demo and checked each result (anonymous 403, matching checksums, VM read allowed and write denied); read the full bucket policy and noted GCP's legacy bindings as a finding.
- **Where AI was wrong:** did not anticipate that the Editor role cannot set bucket IAM (403 on the first apply).

## Task 5: Infrastructure as Code
- **AI did:** drafted the Terraform layout, variable validation, the `for_each` IAM pattern and the drift check with `-detailed-exitcode`.
- **I decided and verified:** applied and verified drift after every change; informed the project owner before granting myself extra roles, then made that change through Terraform in a reviewed PR.
- **Where AI was wrong:** repeatedly underestimated which permissions each step needed, causing 403s at several stages; saved plan files were not gitignored at first.

## Task 6: CI/CD
- **AI did:** designed Workload Identity Federation, Artifact Registry and the deploy workflow with smoke test and rollback; drafted the Terraform, Ansible registry tasks and workflow.
- **I decided and verified:** configured the GitHub variables and environment secret; proved the registry path by hand before automating it; merged and watched the first deploy; tested rollback and roll-forward through the pipeline.
- **Where AI was wrong:** image tags used the short SHA while CI uses the full SHA (fixed); evidence files tripped detect-secrets with public identifiers (WIF path, git SHAs), marked as false positives; docs-only commits also trigger a deploy.

## Task 7: SRE
- **AI did:** designed the monitoring stack and alert rules; drafted the monitoring role, Grafana dashboard, gunicorn multiprocess metrics fix and the game-day script.
- **I decided and verified:** set up Discord delivery; ran the role; checked the targets and exposure; ran the game day, kept the aborted first run as evidence, and read the alert times from Discord.
- **Where AI was wrong:** missed at first that each gunicorn worker kept separate metrics; an evidence one-liner had a Python syntax error; an interrupted run left Alertmanager config unapplied; HighErrorRate behaved poorly at low traffic.

## Bonus: KVM
- **AI did:** drafted the VM scripts, cloud-init seed and image verification.
- **I decided and verified:** enabled VT-x in the BIOS; ran and debugged the build; rehearsed every Ansible role on the VM before the cloud.
- **Where AI was wrong:** the first download was not atomic, so a partial file failed its checksum; several Ansible defaults needed fixing on the VM (`pull: never`, migrate always "changed", apt lock after reboot).

## Documentation
- **AI did:** tidied my write-ups and added the reasoning behind my points, listing every change for me to check; drafted the runbook's diagnostic commands, the README and the incident report's timeline table; proposed the Dependabot triage rule.
- **I decided and verified:** wrote the first drafts of every write-up and the incident report; rewrote one challenges section in my own words after AI flagged it was too close to its notes; applied the Dependabot rule (merged four PRs, closed three).
- **Where AI was wrong:** some tidied versions added sentences I had to check against what I actually did. AI also caught a factual error in my draft (Nginx blocks `/metrics`; it does not serve it).
