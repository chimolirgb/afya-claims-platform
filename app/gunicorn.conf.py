"""Gunicorn settings (loaded with `gunicorn --config gunicorn.conf.py`)."""

import os
import shutil

# Inside the container gunicorn must listen on all interfaces; what is reachable
# from outside is decided by the Compose port mapping (127.0.0.1 only).
bind = "0.0.0.0:8000"  # noqa: S104
workers = int(os.environ.get("GUNICORN_WORKERS", "3"))
timeout = 30  # kill a worker stuck on one request for longer than this
graceful_timeout = 30  # time to finish in-flight requests on restart/deploy
max_requests = 1000  # recycle workers periodically to cap memory growth...
max_requests_jitter = 100  # ...without all of them restarting at once
# Heartbeat files in RAM: /dev/shm is a per-container tmpfs, writable even with a
# read-only root filesystem, and not shared with other users on the host.
worker_tmp_dir = "/dev/shm"  # noqa: S108
accesslog = "-"  # access log to stdout (collected by Docker)
errorlog = "-"

# Metrics from every worker, not just the one a scrape happens to hit: workers
# write their counters to files here and /metrics aggregates them. Set in the
# gunicorn config (not the image) so one-off containers like `migrate` are unaffected.
_DEFAULT_MULTIPROC_DIR = "/tmp/prometheus-multiproc"  # noqa: S108  (tmpfs in Compose)
PROMETHEUS_MULTIPROC_DIR = os.environ.setdefault("PROMETHEUS_MULTIPROC_DIR", _DEFAULT_MULTIPROC_DIR)


def on_starting(server):
    """Start every container with an empty metrics directory."""
    shutil.rmtree(PROMETHEUS_MULTIPROC_DIR, ignore_errors=True)
    os.makedirs(PROMETHEUS_MULTIPROC_DIR, exist_ok=True)


def child_exit(server, worker):
    """Discard data of a worker that exited (max_requests recycles workers)."""
    from prometheus_client import multiprocess

    multiprocess.mark_process_dead(worker.pid)
