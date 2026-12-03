from unittest import mock

import pytest
from django.db.utils import OperationalError

pytestmark = pytest.mark.django_db


def test_healthz_ok(client):
    response = client.get("/healthz")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "database": "ok"}


def test_healthz_db_down_returns_503(client):
    with mock.patch("claims.health.connection") as connection:
        connection.cursor.side_effect = OperationalError("connection refused")
        response = client.get("/healthz")
    assert response.status_code == 503
    # Generic message only: internal error details stay in the server log.
    assert response.json() == {"status": "error", "database": "unreachable"}


def test_healthz_supports_head_requests(client):
    """Uptime checkers and `curl -I` send HEAD, not GET."""
    assert client.head("/healthz").status_code == 200


def test_metrics_exposed(client):
    client.get("/healthz")  # record at least one request
    response = client.get("/metrics")
    assert response.status_code == 200
    assert "django_http_requests_total" in response.content.decode()
