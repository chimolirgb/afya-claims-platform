"""Root URL configuration.

The app lives under /app/ so Nginx can serve the landing page at / (Task 3).
/healthz and /metrics stay at the root for infrastructure tooling; Nginx will
not expose /metrics publicly.
"""

from django.contrib import admin
from django.urls import include, path

from claims.health import healthz

urlpatterns = [
    path("healthz", healthz, name="healthz"),
    path("", include("django_prometheus.urls")),  # /metrics
    path("app/admin/", admin.site.urls),
    path("app/", include("claims.urls")),
]
