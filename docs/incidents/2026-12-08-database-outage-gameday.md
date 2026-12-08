# Incident report: planned database outage (game day)

| | |
|---|---|
| **Date** | Tuesday 8 December 2026 (times in EAT, UTC+3) |
| **Type** | Planned failure test, not a real incident |
| **Severity if real** | High: the application was unavailable to users |
| **Duration of user impact** | About 7.5 minutes |
| **Data loss** | None |

## Summary

I deliberately stopped the PostgreSQL container on the production VM to prove, before a real incident happens, three things: that monitoring detects a database failure, that alerts reach a person, and that the application recovers once the database is back. Had this been a real incident, I would have classed it as high severity, because the application was unavailable and returned HTTP 503 errors.

## Impact

- Users received HTTP 503 on `/healthz` and `/app/` for about 7.5 minutes. The first failed check was at 10:42:38 and the last at 10:49:53.
- No data was lost: the database was stopped cleanly and its data volume was untouched.
- The landing page (`/`) is static and served by Nginx without the database, so it was not affected. The probe only checked `/healthz`, so this was not measured directly.

## Timeline

| Time | Event |
|---|---|
| 10:42:11 | Database container stopped |
| 10:42:38 | First 503 seen by the probe (+27 s) |
| 10:43:36 | DatabaseDown alert firing (+1 min 25 s) |
| 10:44:36 | SiteDown alert firing for `/app/` (+2 min 25 s) |
| 10:44:51 | SiteDown alert firing for `/healthz` (+2 min 40 s) |
| 10:44 | DatabaseDown message arrives in Discord (about 30 s after firing) |
| 10:45 | SiteDown messages arrive in Discord |
| 10:54 | Resolved messages arrive in Discord (about 4–5 minutes after recovery) |Discord |
| 10:49:34 | Database container started |
| 10:50:03 | First successful response (200) seen by the probe |
| 10:49:51 – 10:50:06 | DatabaseDown and SiteDown resolved |
| 10:44 | DatabaseDown message arrives in Discord (about 30 s after firing) |
| 10:45 | SiteDown messages arrive in Discord |
| 10:54 | Resolved messages arrive in Discord (about 4–5 minutes after recovery) |

## Detection

- The cause alert (DatabaseDown) fired about a minute before the symptom alert (SiteDown), so the first message pointed straight at the database.
- From the first user-facing error to the first alert firing took about 1 minute. This delay is deliberate: the rules wait 1 to 2 minutes so short blips do not page anyone.
- Alerts reached Discord about 30 seconds after firing, because Alertmanager waits 30 seconds to group related alerts into one message. Resolved messages took about 4 to 5 minutes, because Alertmanager sends updates for an existing alert group at most once every 5 minutes (`group_interval`).

## Response and recovery

- One action restored service: starting the database container.
- The application recovered on its own. The web container was not restarted; it reconnected to the database by itself about 30 seconds after the database returned.

## Root cause

The failure was injected on purpose, to see what a real database outage looks like and to test the recovery procedure. In production the same symptoms would come from the database crashing, running out of memory or disk space, or a failed upgrade. Running a single database on the same VM as the application makes it a single point of failure.

## What went well

- Alerts fired in the expected order and within the designed times.
- Discord delivery worked, so a person was notified without watching a dashboard.
- The application failed safely: it returned a clear 503 instead of hanging or crash-looping, and no data was lost.
- The application healed itself without a manual restart.
- Everything was captured as timestamped evidence.

## What did not go well

- My first attempt was stopped too early, after only 62 seconds, before any alert could fire. For the second run I built a 7-minute wait into the command so recovery could not happen too soon.
- The probe runs on the same VM it monitors. If the whole VM failed, monitoring would fail with it and no alert would be sent.

## Action items

| Action | Why | Priority |
|---|---|---|
| Move PostgreSQL to a managed database (Cloud SQL) with automated backups and failover | Removes the single point of failure of one database container on the application VM | High |
| Set a database connection timeout in the application | Health checks fail quickly and clearly instead of waiting on a database that is not answering | Medium |
| Document how HighErrorRate behaves at low traffic, and rely on SiteDown for the user-facing view | At low traffic one source of errors dominates the 5-minute ratio, so the alert fires early and clears late | Low |
