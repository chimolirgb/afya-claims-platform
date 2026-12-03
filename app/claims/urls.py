from django.urls import path

from claims import api, views

app_name = "claims"

urlpatterns = [
    path("", views.ClaimListView.as_view(), name="list"),
    path("api/claims/", api.claim_list, name="api-list"),
    path("api/claims/<str:claim_number>/", api.claim_detail, name="api-detail"),
]
