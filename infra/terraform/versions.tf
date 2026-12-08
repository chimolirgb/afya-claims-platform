# Pin Terraform and provider versions so every machine and CI run behaves the same.
# Exact provider versions are recorded in .terraform.lock.hcl (committed).
terraform {
  required_version = ">= 1.14, < 2.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 7.0, < 8.13"
    }
  }

  # State starts locally; it moves to a versioned GCS bucket once the project
  # is reachable (see docs/tasks/05-iac.md, "remote state").
}
