# GitHub Actions authenticates with short-lived OIDC tokens (Workload Identity
# Federation). No service account key exists, so none can leak.

resource "google_service_account" "deployer" {
  account_id   = "afya-deployer"
  display_name = "GitHub Actions deployer (keyless, via Workload Identity Federation)"
}

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"
  depends_on                = [google_project_service.apis]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc"
  display_name                       = "GitHub OIDC"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
  }

  # Only this repository's main branch can obtain credentials: forks, other
  # repos and feature branches are rejected before any role is checked.
  attribute_condition = "assertion.repository == '${var.github_repository}' && assertion.ref == 'refs/heads/main'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# Tokens from that repository may act as the deployer, and as nothing else.
resource "google_service_account_iam_member" "deployer_wif" {
  service_account_id = google_service_account.deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repository}"
}

# What the deployer may do, and nothing more:
resource "google_artifact_registry_repository_iam_member" "deployer_pushes" {
  location   = google_artifact_registry_repository.app.location
  repository = google_artifact_registry_repository.app.name
  role       = "roles/artifactregistry.writer" # push images, this repository only
  member     = "serviceAccount:${google_service_account.deployer.email}"
}

resource "google_storage_bucket_iam_member" "deployer_release_records" {
  bucket = google_storage_bucket.artifacts.name
  role   = "roles/storage.objectUser" # read/write release records, this bucket only
  member = "serviceAccount:${google_service_account.deployer.email}"
}

resource "google_project_iam_member" "deployer_access" {
  for_each = toset([
    "roles/iap.tunnelResourceAccessor", # reach port 22 through IAP
    "roles/compute.osAdminLogin",       # SSH with sudo via OS Login (Ansible become)
    "roles/compute.viewer",             # read-only: resolve the instance for the IAP tunnel
  ])
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.deployer.email}"
}

# OS Login into a VM that runs as a service account requires actAs on that account.
resource "google_service_account_iam_member" "deployer_acts_as_vm" {
  service_account_id = google_service_account.vm.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.deployer.email}"
}
