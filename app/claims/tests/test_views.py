import pytest
from django.urls import reverse

from claims.tests.factories import make_claim

pytestmark = pytest.mark.django_db


def test_claims_page_lists_claims(client):
    make_claim(claim_number="CLM-0001")
    url = reverse("claims:list")
    assert url == "/app/"  # app lives under /app/ so Nginx can serve the landing page at /
    response = client.get(url)
    assert response.status_code == 200
    assert "CLM-0001" in response.content.decode()
