# Task 3: Cloud virtual machine

## Approach

- **Cloud provider: Google Cloud Platform.** I use GCP at my current workplace, so I know its networking and IAM model well, and its pricing is affordable for a workload of this size.
- **Custom VPC and subnet instead of the default network.** The default network comes with permissive firewall rules. A dedicated network starts with nothing allowed, so every open port is a deliberate decision.
- **SSH only through Identity-Aware Proxy (IAP) and OS Login.** Port 22 accepts connections only from Google's IAP range (35.235.240.0/20), so SSH is never exposed to the internet. Access is controlled by IAM roles, not by SSH keys copied onto the server, so it can be granted or revoked centrally.
- **Firewall rules applied by network tag.** The `web` tag allows HTTP on port 80 and the `ssh` tag allows IAP on port 22. UFW on the VM enforces the same rules as a second layer.
- **Static external IP.** The address does not change when the VM restarts, so visitors and the app's configuration can rely on it.
- **cloud-init for the first boot.** It installs Nginx and UFW, applies security headers and creates a landing page filled in from instance metadata (hostname, zone and boot time).
- **Ansible for ongoing configuration.** Once the VM has booted, Ansible manages it with the same roles I rehearsed on the local KVM VM.
- **Nginx as a reverse proxy.** It serves the landing page at `/`, forwards `/app/` and `/healthz` to the Django app, and blocks `/metrics` from the internet (it returns 404), because metrics are for internal monitoring only.
