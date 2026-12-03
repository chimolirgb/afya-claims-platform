from django.contrib import admin

from claims.models import Claim, Facility, Payer


@admin.register(Facility)
class FacilityAdmin(admin.ModelAdmin):
    list_display = ("name", "county", "keph_level")
    search_fields = ("name", "county")


@admin.register(Payer)
class PayerAdmin(admin.ModelAdmin):
    list_display = ("name", "code")
    search_fields = ("name", "code")


@admin.register(Claim)
class ClaimAdmin(admin.ModelAdmin):
    list_display = ("claim_number", "facility", "payer", "amount_kes", "status", "submitted_at")
    list_filter = ("status", "payer")
    search_fields = ("claim_number", "facility__name")
    list_select_related = ("facility", "payer")
