variable "project_id" {
  description = "GCP project ID that owns all resources."
  type        = string
}

variable "region" {
  description = "GCP region. africa-south1 (Johannesburg) is the closest to Nairobi."
  type        = string
  default     = "africa-south1"
}

variable "zone" {
  description = "Zone for the VM, inside var.region."
  type        = string
  default     = "africa-south1-a"
}

variable "machine_type" {
  description = "VM size. e2-medium (2 vCPU, 4 GB) fits the app, PostgreSQL and monitoring."
  type        = string
  default     = "e2-medium"
}

variable "subnet_cidr" {
  description = "Private IPv4 range for the application subnet."
  type        = string
  default     = "10.10.0.0/24"
}

variable "admin_ssh_cidrs" {
  description = <<-EOT
    Optional extra source ranges allowed to SSH directly (e.g. ["203.0.113.7/32"]).
    Empty by default: SSH works only through Identity-Aware Proxy (IAP).
  EOT
  type        = list(string)
  default     = []

  validation {
    condition     = !contains(var.admin_ssh_cidrs, "0.0.0.0/0")
    error_message = "Opening SSH to the whole internet (0.0.0.0/0) is not allowed."
  }
}

variable "admin_members" {
  description = "Identities allowed to SSH via IAP with sudo, e.g. [\"user:alice@example.com\"]."
  type        = list(string)
  default     = []
}
