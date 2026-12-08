# Every GCP service must be enabled per project before use. Managing them here
# makes the project reproducible from an empty state.
locals {
  required_apis = [
    "compute.googleapis.com",           # VMs, networks, firewall, static IPs
    "iap.googleapis.com",               # SSH through Identity-Aware Proxy
    "oslogin.googleapis.com",           # SSH access controlled by IAM, not by copied keys
    "storage.googleapis.com",           # Cloud Storage buckets (Task 4, Terraform state)
    "artifactregistry.googleapis.com",  # container images (Task 6)
    "secretmanager.googleapis.com",     # application secrets
    "iam.googleapis.com",               # service accounts
    "monitoring.googleapis.com",        # VM status checks; Task 7 metrics
    "networkmanagement.googleapis.com", # connectivity tests (SSH troubleshooting)
    "sts.googleapis.com",               # Workload Identity Federation token exchange (Task 6)
    "iamcredentials.googleapis.com",    # short-lived service account tokens for CI (Task 6)
  ]
}

resource "google_project_service" "apis" {
  for_each = toset(local.required_apis)

  service = each.value
  # Keep the API enabled if this resource is removed: other things may depend on it.
  disable_on_destroy = false
}
