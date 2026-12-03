from decimal import Decimal

import pytest
from django.core.exceptions import ValidationError
from django.db import IntegrityError
from django.db.models import ProtectedError

from claims.tests.factories import make_claim, make_facility, make_payer

pytestmark = pytest.mark.django_db


def test_claim_str_is_claim_number():
    assert str(make_claim(claim_number="CLM-0001")) == "CLM-0001"


def test_amount_must_be_positive():
    claim = make_claim()
    claim.amount_kes = Decimal("0")
    with pytest.raises(ValidationError):
        claim.full_clean()


def test_claim_number_is_unique():
    facility, payer = make_facility(), make_payer()
    make_claim(claim_number="CLM-0001", facility=facility, payer=payer)
    with pytest.raises(IntegrityError):
        make_claim(claim_number="CLM-0001", facility=facility, payer=payer)


def test_facility_with_claims_cannot_be_deleted():
    """Financial records must never disappear because a facility was deleted."""
    claim = make_claim()
    with pytest.raises(ProtectedError):
        claim.facility.delete()


def test_keph_level_outside_1_to_6_is_rejected_by_database():
    """objects.create() skips Django validators, so only a DB constraint can stop this."""
    with pytest.raises(IntegrityError):
        make_facility(keph_level=7)
