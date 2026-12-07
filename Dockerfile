# syntax=docker/dockerfile:1
# Afya Claims Hub: production image (gunicorn + Django), non-root, read-only friendly.

# ---- Stage 1: install pinned, hash-verified dependencies into a virtualenv ----
FROM python:3.15-slim-trixie AS builder
ENV PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1
RUN python -m venv /opt/venv
COPY app/requirements.txt /tmp/requirements.txt
RUN /opt/venv/bin/pip install --require-hashes -r /tmp/requirements.txt

# ---- Stage 2: runtime (no pip cache, no requirements files, no build leftovers) ----
FROM python:3.15-slim-trixie AS runtime
LABEL org.opencontainers.image.title="afya-claims" \
      org.opencontainers.image.source="https://github.com/chimolirgb/afya-claims-platform"
ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Apply OS security updates published after the base image was built.
RUN apt-get update \
 && apt-get upgrade -y \
 && rm -rf /var/lib/apt/lists/*

# Dedicated unprivileged user with a fixed UID (predictable file ownership on hosts).
RUN groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --no-create-home \
            --home-dir /nonexistent --shell /usr/sbin/nologin app

COPY --from=builder /opt/venv /opt/venv
WORKDIR /srv/app
# Code stays owned by root: the app user can read it but cannot modify it.
COPY app/ .

# Build-time only: collect static files and precompile bytecode.
# The values below are placeholders for this command; real secrets are injected at runtime.
RUN DJANGO_DEBUG=false DJANGO_SECRET_KEY=collectstatic-build-only POSTGRES_PASSWORD=unused \
    python manage.py collectstatic --noinput --verbosity 0 \
 && python -m compileall -q .

USER app
EXPOSE 8000

# Uses the Python standard library: no curl/wget needed in the image.
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD ["python", "-c", "import sys, urllib.request; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/healthz', timeout=4).status == 200 else 1)"]

CMD ["gunicorn", "--config", "gunicorn.conf.py", "config.wsgi:application"]
