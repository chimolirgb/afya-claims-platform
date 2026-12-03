# Task 1: Version control integration

## Approach
<!-- 3-6 bullets in your own words: repo hygiene, secret scanning, protected main, PR flow, commit style -->
-- Repository hygiene from the first commit: `.gitignore` (secrets, Terraform state, PDFs), `.gitattributes` (LF line endings) and pre-commit hooks for file checks and linting.
- Secret scanning in two layers: detect-secrets locally and GitHub push protection on the server. [YOU: why two layers? one short phrase]
- Protected `main` branch: changes only through pull requests, no force-push, no deletion, no bypass even for the admin.
- Pull request flow: short-lived branches merged into `main`. [YOU: why not a staging branch? one phrase; it's in your ADR]
- Commit style: Conventional Commits, one logical change per commit, body explains why.


## Challenges
<!-- What went wrong and how you solved it. One bullet each. -->
-- `.gitignore` was not saved. I confirmed this with a dummy-file test (`git check-ignore`) and fixed the issue.

- A command chain kept going after a failed commit and merged an incomplete PR. Fixed by chaining dependent commands with `&&` so the run stops at the first failure.
- - Hooks changed files mid-commit, which stopped the commit. I re-staged the fixed files and committed again; for large batches I now run `pre-commit run --all-files` first so formatting is settled before committing.

## Evidence
- Fake AWS key blocked by pre-commit: [task1-secret-scan-blocked.txt](../evidence/task1-secret-scan-blocked.txt)
- Direct push to `main` rejected by ruleset: [task1-direct-push-rejected.txt](../evidence/task1-direct-push-rejected.txt)
- Branching decision: [ADR 0001](../decisions/0001-trunk-based-development.md)
- History: `git log --oneline --graph` (every change merged through a pull request)

## What I'd do next / in production
<!-- e.g. what changes with a team -->
-Require at least 1 approving review before merge
Add a CODEOWNERS file
Make CI checks required before merge
Tag releases with semantic versions (v1.2.0)
