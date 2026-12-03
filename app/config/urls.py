"""Root URL configuration.

Everything lives under /app/ so Nginx can serve the landing page at / (Task 3).
"""

from django.contrib import admin
from django.urls import include, path

urlpatterns = [
    path("app/admin/", admin.site.urls),
    path("app/", include("claims.urls")),
]
