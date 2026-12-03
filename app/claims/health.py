"""Health endpoint used by Docker HEALTHCHECK, CI smoke tests and uptime probes."""

import logging

from django.db import DatabaseError, connection
from django.http import JsonResponse
from django.views.decorators.cache import never_cache
from django.views.decorators.http import require_safe

logger = logging.getLogger(__name__)


@never_cache  # a cached "ok" would hide a real outage
@require_safe  # GET and HEAD only
def healthz(request):
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
    except DatabaseError:
        # Full error goes to the server log; the public response stays generic.
        logger.warning("Health check failed: database unreachable", exc_info=True)
        return JsonResponse({"status": "error", "database": "unreachable"}, status=503)
    return JsonResponse({"status": "ok", "database": "ok"})
