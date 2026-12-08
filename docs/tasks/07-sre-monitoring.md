# Task 7: Monitoring, alerting and incident response

## Approach

- **Monitoring stack deployed with Ansible.** A `monitoring` role runs Prometheus, Alertmanager and Grafana, plus three exporters: node-exporter for the host (CPU, memory, disk), postgres-exporter for the database, and blackbox-exporter, which requests the public URL the way a user would.
- **Nothing exposed to the internet.** Every dashboard and exporter listens on `127.0.0.1` only, and I reach them through an IAP SSH tunnel. I confirmed that all five monitoring ports time out from the internet.
- **Hardened containers.** Read-only filesystems, all Linux capabilities dropped, no privilege escalation, and pinned image versions so an upgrade is always a deliberate change.
- **Seven alert rules**, each tied to something a user would notice or that predicts an outage: site down, database down, a scrape target down, 5xx error rate above 5%, p95 latency above 1 second, disk below 15% free, and memory above 90%. Each rule waits for a set time before firing so short blips do not page anyone.
- **Configuration validated before it is installed.** `promtool` checks the alert rules and `amtool` checks the Alertmanager configuration, so a mistake cannot take monitoring down.
- **Grafana provisioned from code.** The Prometheus datasource and the service dashboard are files in the repository, not manual clicks.
- **Alerts delivered to Discord.** The webhook URL is kept in the Ansible vault and the Alertmanager config file is readable only by Alertmanager.
- **App fix for accurate metrics.** Gunicorn runs several worker processes and each kept its own counters, so every scrape returned whichever worker answered and the numbers jumped around. I enabled Prometheus multiprocess mode so `/metrics` adds up all workers, and confirmed the request counter now only rises.
- **Game day.** I stopped the database for about seven minutes to test the whole chain. Users saw errors within 27 seconds, DatabaseDown fired after 1 minute 25 seconds and SiteDown after 2 minutes 25 seconds, both were delivered to Discord, and the app recovered on its own about 30 seconds after the database returned, without being restarted.

## Challenges

- **An interrupted Ansible run left the Alertmanager configuration written but not applied.** The new file (with Discord delivery) was on disk, but Alertmanager was still running the old one because the run stopped before the restart handler ran. I compared the configuration Alertmanager was actually running with the file on disk, then restarted it. It is the same lesson as the Nginx issue in Task 3: check the running state, not just the file.
- **HighErrorRate fired early and cleared late.** The rule measures errors over a 5-minute window. A first, shorter test outage left errors inside that window, so the alert fired sooner than its 5-minute wait suggested, and it cleared about 5 minutes after the site had recovered. At low traffic one source of errors also dominates the ratio, so for user-facing outages I rely on SiteDown, and treat this alert as a trend signal.
