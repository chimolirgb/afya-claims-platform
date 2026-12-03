# AI usage log

Tool: **Claude (Anthropic)**, used through the Claude app with the **Superpowers** workflow (brainstorming → written design → written plan → guided task-by-task execution with verification).

Rules I followed:
- I ran every command myself and read every file before committing it.
- No credentials, tokens or keys were pasted into the AI tool.
- Security rules, firewall rules and permissions were only applied once I could explain them.
- Task documentation (approach and challenges), the incident response runbook and the AI reflection are written by me without AI.
- Commits containing AI-drafted content carry the trailer `Assisted-by: Claude (Anthropic)`.

<!-- Add one row per task as you go. Be specific: what was generated, what you changed, what AI got wrong. -->

This log is my own record of AI use; its wording was tidied with AI.

| Task | What AI was used for | What I decided / verified myself | Where AI was wrong or incomplete |
|---|---|---|---|
| Planning | Mapped the job description's stack onto the assessment tasks. Proposed architecture options (single VM / Cloud SQL / Cloud Run) and drafted the design doc and Plan 1 (Superpowers: brainstorming → writing-plans). Researched the company to choose an app domain (provider–payer claims). | Chose GCP, Python/Django, Terraform + Ansible and the week plan. Challenged the branching model (staging branch? what does CI/CD deploy to?), which led to trunk-based development with an approval gate and automatic rollback. Chose to paste files myself rather than let AI write to my disk. | — |
| Workstation setup | Generated install commands (pipx tools, GitHub CLI apt repo) and explained `signed-by` key pinning. | Ran diagnostics that found three issues: VT-x disabled in BIOS, Docker's apt key in the legacy global keyring, HashiCorp repo disabled by the OS upgrade. Verified Docker's key fingerprint before trusting it; listed the keyring before deleting anything. | — |
| 1 — Version control | Generated `.gitignore`, `.gitattributes`, the pre-commit config, GitHub security and merge-setting commands, the branch ruleset JSON, the README and doc templates. | Tested every guardrail by trying to break it: dummy files against `.gitignore`, a fake AWS key against detect-secrets, a `--no-verify` push against the ruleset. The `.gitignore` test caught that the file had not been saved. Diagnosed network failures layer by layer (DNS → HTTPS → endpoint) instead of retrying blindly. | A verification command used a field `gh repo view` does not support (`securityAndAnalysis`). The pre-commit config used the deprecated `ruff` hook ID. The README referenced `.env.example` before it existed. |
| 2 — Docker | | | |
| 3 — Cloud VM | | | |
| 4 — Cloud storage | | | |
| 5 — IaC | | | |
| 6 — CI/CD | | | |
| 7 — SRE | | | |
| Bonus — KVM | | | |
