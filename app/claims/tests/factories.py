"""Helpers that create valid test data. All names are invented."""

from decimal import Decimal

from claims.models import Claim, Facility, Payer


def make_facility(name="Example County Hospital", county="Nairobi", keph_level=4):
    return Facility.objects.create(name=name, county=county, keph_level=keph_level)


def make_payer(name="Example Health Insurance", code="EHI"):
    return Payer.objects.create(name=name, code=code)


def make_claim(
    claim_number="CLM-0001",
    facility=None,
    payer=None,
    amount_kes=Decimal("1500.00"),
    status="submitted",
):
    """Create a claim. Pass shared facility/payer when creating several claims."""
    return Claim.objects.create(
        claim_number=claim_number,
        facility=facility or make_facility(),
        payer=payer or make_payer(),
        amount_kes=amount_kes,
        status=status,
    )
