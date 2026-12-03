from decimal import Decimal

import pytest
from django.urls import reverse

from claims.tests.factories import make_claim, make_facility, make_payer

pytestmark = pytest.mark.django_db

ITEM_KEYS = {"claim_number", "facility", "payer", "amount_kes", "status", "submitted_at"}


@pytest.fixture
def two_claims():
    facility, payer = make_facility(), make_payer()
    make_claim("CLM-0001", facility, payer, Decimal("1500.00"), "submitted")
    make_claim("CLM-0002", facility, payer, Decimal("250.50"), "approved")


def test_api_list_returns_claims(client, two_claims):
    response = client.get(reverse("claims:api-list"))
    assert response.status_code == 200
    body = response.json()
    assert body["count"] == 2
    assert all(set(item) == ITEM_KEYS for item in body["results"])
    amounts = {item["claim_number"]: item["amount_kes"] for item in body["results"]}
    assert amounts["CLM-0001"] == "1500.00"  # string keeps exact decimal precision


def test_api_filters_by_status(client, two_claims):
    response = client.get(reverse("claims:api-list"), {"status": "approved"})
    body = response.json()
    assert body["count"] == 1
    assert body["results"][0]["claim_number"] == "CLM-0002"


def test_api_invalid_status_returns_400(client, two_claims):
    response = client.get(reverse("claims:api-list"), {"status": "paid"})
    assert response.status_code == 400
    assert response.json() == {"error": "invalid status"}


def test_api_detail_returns_claim(client, two_claims):
    response = client.get(reverse("claims:api-detail", args=["CLM-0002"]))
    assert response.status_code == 200
    assert response.json()["status"] == "approved"


def test_api_detail_missing_returns_404(client):
    response = client.get(reverse("claims:api-detail", args=["CLM-9999"]))
    assert response.status_code == 404
    assert response.json() == {"error": "not found"}
