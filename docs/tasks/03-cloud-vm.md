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

## Challenges

- **Nginx returned 404 on `/app/` after the first Ansible run.** The configuration on disk was correct, and it took me a moment to realise it was not live. The role had queued the Nginx reload as a handler, which Ansible runs at the end of the play, but the play failed on a later task before reaching that point, so the reload never happened. I confirmed this by seeing `/app/` return 404, reloading Nginx manually, and seeing it return 200. I fixed the cause in two places: the Nginx role now runs `meta: flush_handlers` so its changes are live before the app role checks them, and `ansible.cfg` sets `force_handlers = True` so handlers still run if a later task fails.
- **Django returned 400 (`DisallowedHost`) on the public IP.** The VM only knows its internal address (10.10.0.2), because the public IP belongs to Google's network edge. Django rejects requests for any host it has not been told about, so I set the public host (34.35.129.146) explicitly in the Ansible inventory. It feeds both `ALLOWED_HOSTS` and the CSRF trusted origins. Django refusing unknown hosts is the correct, secure behaviour; it just needed to be configured.
