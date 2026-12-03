# ADR 0001: Trunk-based development with a protected main branch

- **Status:** Accepted
- **Date:** 2026-12-03

<!-- Write the sections below in your own words. Keep each to a few sentences. -->

## Context

<!-- What situation forced a decision? (one environment, solo developer, deadline, need for a reviewable history) -->

- **One production environment:** a single GCP VM (Task 3), which the CD pipeline deploys to (Task 6).
- **One developer:** myself. GitHub does not allow approving your own pull request, so there is no human reviewer.
- **`main` is what gets deployed:** whatever lands on `main` ends up in production.
- **One-week deadline.**



## Options considered

<!-- GitFlow, environment branches (staging -> main), trunk-based. One line each on the trade-off. -->
| Option | Good for | Fit for this project |
|---|---|---|
| GitFlow (`develop`, `release/*`, `main`) | Software shipped in numbered versions (mobile apps, on-premise installs), maintaining several releases at once | Poor: no versioned releases, one developer; the extra branches add process without reducing risk |
| Environment branches (`staging` → `main`) | Teams that want a visible promotion step | Poor: merging to `main` triggers a new build, so production runs an image that was never tested on staging; long-lived branches drift; there is no staging VM |
| Trunk-based (short-lived branches → protected `main`) | Continuously deployed web services | Good: one deployable branch, small reviewable changes, build once and promote the same image |
## Decision

Use **trunk-based development**: short-lived branches (`feat/`, `fix/`, `docs/`, `ci/`) merged into `main` only through pull requests.

**Main reason:** the artifact that reaches production is exactly the artifact that was tested. It is built once, tagged with the commit SHA, and promoted, never rebuilt.

Enforced by:
- Ruleset `protect-main`: pull request required, no force-push, no deletion, no bypass (including the repository admin).
- Pre-commit hooks locally, plus GitHub secret scanning with push protection on the server.
- Merge commits only (pull request boundaries stay visible in history); merged branches deleted automatically.
- Planned (Task 6): required CI status checks, a manual approval gate for production, automatic rollback on a failed smoke test, and manual redeploy of any previous SHA.

## Consequences

<!-- What gets easier, what gets harder, and what you would change with a team or a second environment. -->

**Positive**
- `main` is always deployable; rollback means redeploying a previous SHA.
- History is readable: every change arrives through a described pull request.

**Accepted trade-offs**
- No peer review (0 required approvals). Automated checks stand in for a reviewer, so protection is only as good as the tests.
- No separate staging VM. Staging-style checks run in CI on a temporary Docker Compose stack instead.

**What I would change**
- **With a team:** require at least one approval and add a `CODEOWNERS` file.
- **With a second VM:** deploy the same SHA to staging, verify, then promote to production.
- **In a regulated health setting:** signed commits and tagged releases, for audit.
