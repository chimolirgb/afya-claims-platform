# --- Task 4: application assets bucket --------------------------------------------
# Bucket names are global across all of Google Cloud, so they are prefixed with
# the (globally unique) project ID.
resource "google_storage_bucket" "assets" {
  name     = "${var.project_id}-assets"
  location = var.region

  uniform_bucket_level_access = true       # IAM only; no per-object ACLs
  public_access_prevention    = "enforced" # can never be made public, even by mistake
  force_destroy               = false      # refuse to delete a bucket that still holds data

  versioning {
    enabled = true # overwritten or deleted files can be recovered
  }

  lifecycle_rule {
    condition {
      days_since_noncurrent_time = 30
    }
    action {
      type = "Delete" # old versions are kept for 30 days, then removed
    }
  }

  depends_on = [google_project_service.apis["storage.googleapis.com"]]
}

# The VM may read objects from this bucket, and nothing else.
# Granted on the bucket (not the project): least privilege.
resource "google_storage_bucket_iam_member" "vm_reads_assets" {
  bucket = google_storage_bucket.assets.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.vm.email}"
}

# --- Task 6: CI/CD release artifacts -------------------------------------------------
resource "google_storage_bucket" "artifacts" {
  name     = "${var.project_id}-artifacts"
  location = var.region

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  lifecycle_rule {
    condition {
      age = 90
    }
    action {
      type = "Delete" # release bundles older than 90 days are removed
    }
  }

  depends_on = [google_project_service.apis["storage.googleapis.com"]]
}
