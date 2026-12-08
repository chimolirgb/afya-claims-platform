# Runbook: incident response for Afya Claims production

## Purpose and scope

This runbook is for the on-call engineer responsible for Afya Claims production (`afya-web-1`, GCP project `virtual-silo-466315-b2`, zone `africa-south1-a`). It covers what to do when each alert fires, how to gain access, how to roll back a release, and how to close an incident.

Every alert delivered to Discord `#alerts` links to this document.

## Quick reference

| Alert | Severity | First action |
|---|---|---|
| [SiteDown](#sitedown) | Critical | Find the failing layer: public, Nginx, app or database |
| [DatabaseDown](#databasedown) | Critical | Check and start the `db` container |
| [HighErrorRate](#higherrorrate) | Critical | Check for a recent deploy; roll back if so |
| [HighLatencyP95](#highlatencyp95) | Warning | Check host CPU and memory pressure |
| [DiskSpaceLow](#diskspacelow) | Warning | Free space: old images and logs |
| [MemoryPressure](#memorypressure) | Warning | Find the container using the most memory |
| [ScrapeTargetDown](#scrapetargetdown) | Warning | Restore the target: its own alerts cannot fire |

## Severity levels

| Severity | Definition | Response time |
|---|---|---|
| **Critical** | Users are affected now: the site is down, the database is unreachable or requests are failing | Immediately, at any time |
| **Warning** | Service is degraded or will become a problem if left alone | Within working hours, before it becomes critical |

## Standard incident procedure

1. **Acknowledge.** Reply in a thread on the alert in Discord ("Investigating – <name>") and open a ticket, so nobody duplicates the work.
2. **Assess impact.** Confirm what users see: `curl -s -o /dev/null -w '%{http_code}\n' http://34.35.129.146/healthz`.
3. **Communicate.** Post short updates in the thread: what is broken, what you are doing, and when the next update will be.
4. **Mitigate first, investigate after.** Restore service with a rollback or restart before starting root cause analysis.
5. **Confirm recovery.** The alert shows RESOLVED in Discord, `/healthz` returns 200 and the Grafana dashboard is green.
6. **Follow up.** Write an incident report for every critical incident, with a timeline and action items (see `docs/incidents/`).

## Access

```bash
# Shell on the VM (IAP + OS Login; requires the IAP tunnel and OS Login roles)
gcloud compute ssh afya-web-1 --zone africa-south1-a --tunnel-through-iap

# Dashboards: Grafana localhost:3000, Prometheus localhost:9090, Alertmanager localhost:9093
gcloud compute ssh afya-web-1 --zone africa-south1-a --tunnel-through-iap -- -N \
  -L 3000:127.0.0.1:3000 -L 9090:127.0.0.1:9090 -L 9093:127.0.0.1:9093
```

| Component | Path on the VM |
|---|---|
| Application stack | `/opt/afya-claims` |
| Monitoring stack | `/opt/afya-monitoring` |

## Alerts

### SiteDown

**Critical.** The public HTTP probe has failed for 2 minutes.

Isolate the failing layer:

```bash
curl -s -o /dev/null -w 'via nginx: %{http_code}\n' http://127.0.0.1/healthz
curl -s -o /dev/null -w 'app direct: %{http_code}\n' http://127.0.0.1:8001/healthz
sudo systemctl status nginx --no-pager | head -5; sudo nginx -t
cd /opt/afya-claims && sudo docker compose ps
```

| Result | Failing layer |
|---|---|
| Both return 200, but the public URL fails | GCP firewall, static IP or network path |
| App direct returns 200, via Nginx fails | Nginx |
| App direct returns 503 | Database: go to [DatabaseDown](#databasedown) |
| App direct does not answer | The `web` container |

Remediation: `sudo systemctl reload nginx`, or `sudo docker compose up -d web`. If the failure started after a deploy, [roll back](#rollback) first.

### DatabaseDown

**Critical.** postgres-exporter has been unable to reach the database for 1 minute.

```bash
cd /opt/afya-claims && sudo docker compose ps db
sudo docker compose logs db --tail 50
df -h /                         # a full disk is a common cause
sudo docker compose start db    # or: sudo docker compose up -d db
```

- The application reconnects on its own about 30 seconds after the database is healthy (verified in the 8 December game day). Do not restart the `web` container unless it stays unhealthy.
- **Never delete the `pgdata` volume.** It holds all application data.

### HighErrorRate

**Critical.** More than 5% of requests have returned 5xx for 5 minutes.

```bash
cd /opt/afya-claims && sudo docker compose logs web --tail 100 | grep -iE 'error|exception|traceback'
gh run list --workflow=Deploy --limit 3    # from your laptop: was there a recent deploy?
```

- If the errors started right after a deploy, [roll back](#rollback) first and investigate afterwards.
- At low traffic a single failing source can dominate the ratio. Confirm user impact with SiteDown and the Grafana panels before treating it as widespread.

### HighLatencyP95

**Warning.** 95th percentile latency has been above 1 second for 10 minutes.

```bash
sudo docker stats --no-stream
uptime; free -m
```

Common causes are CPU or memory pressure, slow database queries and traffic spikes; check the host panel in Grafana. Options: increase gunicorn workers, or move to a larger machine type through Terraform.

### DiskSpaceLow

**Warning.** The root disk has had less than 15% free for 10 minutes.

```bash
df -h /; sudo docker system df
sudo du -xh /var --max-depth=2 2>/dev/null | sort -h | tail -10
sudo docker image prune -a --filter "until=168h"   # images unused for 7+ days
sudo journalctl --vacuum-time=7d
```

Old images are safe to remove, because rollbacks pull from Artifact Registry. **Never prune volumes.**

### MemoryPressure

**Warning.** Memory usage has been above 90% for 10 minutes.

```bash
free -m
sudo docker stats --no-stream --format 'table {{.Name}}\t{{.MemUsage}}'
```

Identify the container using the most memory and restart it if it is leaking. Gunicorn already recycles workers (`max_requests`). The long-term fix is a larger machine type or a managed database.

### ScrapeTargetDown

**Warning, but treat it seriously.** Prometheus cannot scrape a target, so that target's own alerts cannot fire.

```bash
cd /opt/afya-monitoring && sudo docker compose ps
sudo docker compose logs <service> --tail 50
sudo docker compose up -d
```

## Rollback

The fastest mitigation after a bad deploy.

```bash
# From your laptop: find what is live and what it replaced
gcloud storage cat gs://virtual-silo-466315-b2-artifacts/releases/current
gcloud storage cat gs://virtual-silo-466315-b2-artifacts/releases/<current-sha>.json   # see "previous"

# Redeploy the previous release through the pipeline (same checks, same smoke test)
gh workflow run Deploy --ref main -f image_sha=<previous-sha>
gh run watch $(gh run list --workflow=Deploy --limit 1 --json databaseId -q '.[0].databaseId') --exit-status
```

- The pipeline also rolls back automatically if a deploy's smoke test fails.
- Rolling back code does not undo database migrations, so migrations must stay backward compatible.

## Planned maintenance: silencing alerts

```bash
sudo docker exec afya-monitoring-alertmanager-1 amtool silence add alertname=~".+" \
  --duration=30m --comment="planned maintenance: <reason>" --alertmanager.url=http://127.0.0.1:9093
```

Always set a duration, so a forgotten silence expires on its own.

## Escalation and known limitations

- **Escalation:** contact the GCP project owner for anything that needs IAM or billing changes.
- **Monitoring runs on the same VM it monitors.** If the VM itself is down, no alert fires. If the site is unreachable and Discord is silent, check the VM directly:
  `gcloud compute instances describe afya-web-1 --zone africa-south1-a --format='value(status)'`
