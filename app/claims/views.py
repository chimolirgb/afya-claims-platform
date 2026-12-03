from django.views.generic import ListView

from claims.models import Claim


class ClaimListView(ListView):
    """HTML page listing the most recent claims."""

    template_name = "claims/claim_list.html"
    context_object_name = "claims"
    paginate_by = 50

    def get_queryset(self):
        # select_related joins facility and payer in one query (avoids N+1 queries).
        return Claim.objects.select_related("facility", "payer")
