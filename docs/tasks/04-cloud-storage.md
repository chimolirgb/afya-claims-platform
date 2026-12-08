# Task 4: Cloud storage

## Approach

- **Two buckets with separate purposes.** `assets` holds application files; `artifacts` holds release records written by the CI/CD pipeline (Task 6). Keeping them separate means each can have its own permissions and retention.
- **Uniform bucket-level access.** Permissions are set once on the bucket through IAM, with no per-object ACLs, so there is one place to check who can read what.
- **Public access prevention enforced.** No object can be made public, even by mistake.
- **Versioning on, with a lifecycle rule.** An overwritten or deleted object can be recovered, and the lifecycle rule stops old versions from piling up indefinitely.
- **Least privilege for the VM.** The VM's service account has `objectViewer` on the `assets` bucket only: it can read, but not write or delete.
- **Verified from the command line.** I uploaded a file, listed it, showed the bucket's security settings and IAM policy, confirmed an anonymous request is refused (HTTP 403), downloaded it and matched the SHA-256 checksum, and confirmed from the VM that reading works but writing is denied.
