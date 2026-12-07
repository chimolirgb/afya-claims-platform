# Who may SSH to the VM: IAP tunnel + OS Login with sudo. Access is granted to
# named identities in code (reviewed, versioned), not by clicking in the console.
locals {
  admin_roles = ["roles/iap.tunnelResourceAccessor", "roles/compute.osAdminLogin"]
  admin_bindings = {
    for pair in setproduct(var.admin_members, local.admin_roles) :
    "${pair[0]}|${pair[1]}" => { member = pair[0], role = pair[1] }
  }
}

resource "google_project_iam_member" "admin_access" {
  for_each = local.admin_bindings

  project = var.project_id
  role    = each.value.role
  member  = each.value.member
}
