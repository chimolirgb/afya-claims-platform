# Every VPC has two implied rules: deny all ingress, allow all egress.
# The rules below open only what is needed, only to the VMs that need it (by tag).

resource "google_compute_firewall" "allow_http" {
  name        = "afya-allow-http"
  network     = google_compute_network.main.id
  description = "Public web traffic to Nginx."
  direction   = "INGRESS"

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web"]

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }
}

resource "google_compute_firewall" "allow_ssh_iap" {
  name        = "afya-allow-ssh-from-iap"
  network     = google_compute_network.main.id
  description = "SSH only through Identity-Aware Proxy (Google's published IAP TCP range)."
  direction   = "INGRESS"

  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["ssh"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

# Optional direct SSH from named admin addresses; created only if any are set.
resource "google_compute_firewall" "allow_ssh_admin" {
  count = length(var.admin_ssh_cidrs) > 0 ? 1 : 0

  name        = "afya-allow-ssh-from-admins"
  network     = google_compute_network.main.id
  description = "Direct SSH from explicitly listed admin IP ranges."
  direction   = "INGRESS"

  source_ranges = var.admin_ssh_cidrs
  target_tags   = ["ssh"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}
