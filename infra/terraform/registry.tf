# Container images built once by CI and deployed by git SHA (Task 6).
resource "google_artifact_registry_repository" "app" {
  repository_id = "afya"
  location      = var.region
  format        = "DOCKER"
  description   = "Afya Claims images, tagged with the git commit SHA"

  # A SHA tag can never be overwritten: what was tested is what is deployed,
  # and a rollback target cannot silently change.
  docker_config {
    immutable_tags = true
  }

  # Keep the 10 newest images (rollback targets); delete anything else after 30 days.
  cleanup_policies {
    id     = "keep-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = 10
    }
  }
  cleanup_policies {
    id     = "delete-old"
    action = "DELETE"
    condition {
      older_than = "2592000s"
    }
  }

  depends_on = [google_project_service.apis]
}

# The VM pulls images with its own identity: read-only, this repository only.
resource "google_artifact_registry_repository_iam_member" "vm_pulls" {
  location   = google_artifact_registry_repository.app.location
  repository = google_artifact_registry_repository.app.name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${google_service_account.vm.email}"
}
