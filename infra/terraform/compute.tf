# --- Static external IP (Task 3: "have a static IP address") ------------------
resource "google_compute_address" "web" {
  name         = "afya-web-ip"
  region       = var.region
  address_type = "EXTERNAL"

  depends_on = [google_project_service.apis["compute.googleapis.com"]]
}

# --- Dedicated service account for the VM ---------------------------------------
# Not the default Compute Engine service account, which has project Editor.
# It starts with no roles; later tasks grant only what they need
# (Artifact Registry reader, Secret Manager accessor, read access to one bucket).
resource "google_service_account" "vm" {
  account_id   = "afya-vm"
  display_name = "Afya Claims VM"
  description  = "Identity of the application VM. Least privilege: roles added per need."

  depends_on = [google_project_service.apis["iam.googleapis.com"]]
}

# --- Ubuntu 24.04 LTS image (newest in the family at creation time) -------------
data "google_compute_image" "ubuntu" {
  family  = "ubuntu-2404-lts-amd64"
  project = "ubuntu-os-cloud"
}

# --- The VM -----------------------------------------------------------------------
resource "google_compute_instance" "web" {
  name         = "afya-web-1"
  machine_type = var.machine_type
  zone         = var.zone
  tags         = ["web", "ssh"] # matched by the firewall rules' target_tags

  # Lets Terraform stop the VM to apply changes such as a new machine type.
  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image = data.google_compute_image.ubuntu.self_link
      size  = 30
      type  = "pd-balanced"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.app.id
    access_config {
      nat_ip = google_compute_address.web.address # attach the static IP
    }
  }

  metadata = {
    enable-oslogin         = "TRUE" # SSH access is granted by IAM, not by copied keys
    block-project-ssh-keys = "TRUE" # ignore any project-wide SSH keys
    user-data              = file("${path.module}/cloud-init.yaml")
  }

  service_account {
    email = google_service_account.vm.email
    # Broad OAuth scope; what the VM can actually do is decided by IAM roles
    # on the service account (Google's recommended practice).
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  lifecycle {
    # A newer image in the family must not trigger replacing the running VM.
    ignore_changes = [boot_disk[0].initialize_params[0].image]
  }
}
