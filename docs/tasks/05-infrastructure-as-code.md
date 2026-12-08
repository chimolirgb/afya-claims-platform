# Task 5: Infrastructure as Code

## Approach

- **Terraform with the Google provider.** Terraform is pinned to version 1.14 or later and the provider to the 7.x series, with exact versions recorded in the lock file, so every run uses the same tooling.
- **Files split by concern.** `apis`, `network`, `firewall`, `compute`, `storage`, `iam`, `registry`, `deploy-identity` and `outputs` each hold one part of the system, so a change to the firewall, for example, is reviewed in one small file.
- **Variables with validation.** Inputs are checked before anything is created. For example, `admin_ssh_cidrs` rejects `0.0.0.0/0`, so SSH cannot be opened to the whole internet by mistake. A `terraform.tfvars.example` file is committed; the real `terraform.tfvars` is ignored by git.
- **Labels on every resource.** `default_labels` tags everything with the project and environment, which makes costs and ownership easy to trace.
- **`ignore_changes` on the boot image.** Google publishes new Ubuntu images regularly. Without this, a newer image would make Terraform want to rebuild the running VM.
- **IAM bindings generated with `for_each` over `setproduct`.** Each member gets each role from one list, so access is added or removed by editing a list rather than copying blocks.
- **Drift check after every apply.** `terraform plan -detailed-exitcode` returns 0 when the cloud matches the code, 2 when changes are pending, and 1 on error. I relied on the exit code, not the wording of the output.
- **Checked in CI.** Every pull request runs `terraform fmt -check` and `terraform validate`.


## Challenges

- **Repeated 403 errors from IAM policies.** I hit permission errors at several stages: the bucket IAM binding, the Workload Identity pool, Artifact Registry permissions and service account permissions. My Editor role can create most resources but cannot change who has access to them. Partial applies were safe because Terraform's state recorded what had already been created. Before giving myself the extra roles, I told the project owner, then added the roles through Terraform in a reviewed pull request, so the change is recorded and reversible.
- **A plan showed no changes when I expected two.** My edit to `apis.tf` had not been saved. I caught it because I check the plan's exit code (`-detailed-exitcode` returned 0 instead of 2) rather than reading the output, then saved the file and re-ran the plan.
