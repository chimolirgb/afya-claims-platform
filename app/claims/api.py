"""Read-only JSON API for claims.

Plain Django views: two GET endpoints do not justify adding Django REST Framework.
"""

from django.http import JsonResponse
from django.views.decorators.http import require_GET

from claims.models import Claim

MAX_RESULTS = 100


def _serialize(claim):
    return {
        "claim_number": claim.claim_number,
        "facility": claim.facility.name,
        "payer": claim.payer.name,
        "amount_kes": str(claim.amount_kes),  # string keeps exact decimal precision
        "status": claim.status,
        "submitted_at": claim.submitted_at.isoformat(),
    }


@require_GET
def claim_list(request):
    claims = Claim.objects.select_related("facility", "payer")
    status = request.GET.get("status")
    if status is not None:
        if status not in Claim.Status.values:
            return JsonResponse({"error": "invalid status"}, status=400)
        claims = claims.filter(status=status)
    results = [_serialize(claim) for claim in claims[:MAX_RESULTS]]
    return JsonResponse({"count": claims.count(), "results": results})


@require_GET
def claim_detail(request, claim_number):
    try:
        claim = Claim.objects.select_related("facility", "payer").get(claim_number=claim_number)
    except Claim.DoesNotExist:
        return JsonResponse({"error": "not found"}, status=404)
    return JsonResponse(_serialize(claim))
