# Task 6: CI/CD pipeline

## Approach

- **CI on every pull request (already in place).** Pre-commit checks, pytest against a real PostgreSQL 16 database, Terraform format and validation, Ansible lint, and a container build with a Trivy vulnerability scan and smoke test. These are required checks, so nothing reaches `main` without passing them.
- **Keyless authentication with Workload Identity Federation.** GitHub Actions exchanges its own short-lived token for Google credentials that expire within an hour. Only this repository's `main` branch is allowed to do this, and no service account key exists anywhere, so there is no long-lived secret to leak.
- **Artifact Registry with immutable tags.** Every image is tagged with the full git commit SHA and a tag can never be overwritten, so what was tested is exactly what gets deployed, and a rollback target cannot change.
- **The VM pulls images with its own identity.** It uses a short-lived token from the GCP metadata server, so no registry password is stored on the server.
- **Deploy on merge to `main`.** The workflow builds the image, scans it, pushes it, deploys only the application with Ansible over IAP, smoke-tests the public URL and records the release in the `artifacts` bucket. If the deploy or smoke test fails, it rolls back to the previous release automatically.
- **Manual rollback.** The workflow can also be started by hand with any earlier image SHA to redeploy it. I tested this by rolling back to the previous release and forward again.
- **Proven by hand before automating.** I pushed an image and deployed it from the registry manually first, then automated the same steps in the pipeline.

## Challenges

- **Permission errors (403).** The pipeline's cloud resources needed IAM changes that my role could not make at first. This is described under Task 5.
- **Image tags did not match.** Ansible tagged images with the short commit SHA, but GitHub Actions uses the full 40-character SHA, so a deploy would look for an image that did not exist. I changed the default to the full SHA so local runs and the pipeline name the same image identically.
