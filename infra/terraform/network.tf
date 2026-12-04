# Custom-mode VPC: no automatic subnets in every region; we define each range.
resource "google_compute_network" "main" {
  name                    = "afya-vpc"
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"

  # Explicit dependency: nothing in this block references the API resource,
  # so Terraform would otherwise try to create the VPC before Compute is enabled.
  depends_on = [google_project_service.apis["compute.googleapis.com"]]
}

resource "google_compute_subnetwork" "app" {
  name          = "afya-app-${var.region}"
  region        = var.region
  ip_cidr_range = var.subnet_cidr
  network       = google_compute_network.main.id # implicit dependency on the VPC

  # Lets the VM reach Google APIs (Artifact Registry, Secret Manager, Storage)
  # over Google's network.
  private_ip_google_access = true
}
