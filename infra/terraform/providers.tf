provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone

  # Applied to every resource that supports labels: cost tracking and ownership.
  default_labels = {
    app        = "afya-claims"
    managed_by = "terraform"
  }
}
