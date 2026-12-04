output "web_ip" {
  description = "Static public IP of the web VM."
  value       = google_compute_address.web.address
}

output "web_url" {
  description = "Landing page URL."
  value       = "http://${google_compute_address.web.address}/"
}

output "instance_name" {
  value = google_compute_instance.web.name
}

output "vm_service_account" {
  value = google_service_account.vm.email
}

output "ssh_command" {
  description = "SSH through Identity-Aware Proxy (no public port 22 needed)."
  value       = "gcloud compute ssh ${google_compute_instance.web.name} --zone ${var.zone} --project ${var.project_id} --tunnel-through-iap"
}

output "assets_bucket" {
  value = google_storage_bucket.assets.name
}

output "artifacts_bucket" {
  value = google_storage_bucket.artifacts.name
}
