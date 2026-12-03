"""Gunicorn settings (loaded with `gunicorn --config gunicorn.conf.py`)."""

import os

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
