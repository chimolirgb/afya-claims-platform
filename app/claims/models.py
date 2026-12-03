"""Domain models for provider-payer health claims."""

from decimal import Decimal

from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.db.models import Q


class Facility(models.Model):
    """A healthcare provider (hospital, clinic) that submits claims."""

    name = models.CharField(max_length=200, unique=True)
    county = models.CharField(max_length=100)
    keph_level = models.PositiveSmallIntegerField(
        validators=[MinValueValidator(1), MaxValueValidator(6)],
        help_text="Kenya Essential Package for Health level (1-6).",
    )

    class Meta:
        ordering = ["name"]
        verbose_name_plural = "facilities"
        constraints = [
            # Enforced by PostgreSQL too, not only by Django validation.
            models.CheckConstraint(
                condition=Q(keph_level__gte=1) & Q(keph_level__lte=6),
                name="facility_keph_level_1_to_6",
            ),
        ]

    def __str__(self):
        return self.name


class Payer(models.Model):
    """An insurer that receives and decides on claims."""

    name = models.CharField(max_length=200, unique=True)
    code = models.CharField(max_length=20, unique=True)

    class Meta:
        ordering = ["name"]

    def __str__(self):
        return self.name


class Claim(models.Model):
    """A request from a facility to a payer to pay for care delivered."""

    class Status(models.TextChoices):
        SUBMITTED = "submitted", "Submitted"
        APPROVED = "approved", "Approved"
        REJECTED = "rejected", "Rejected"

    claim_number = models.CharField(max_length=30, unique=True)
    # PROTECT: a facility or payer with claims cannot be deleted (financial audit trail).
    facility = models.ForeignKey(Facility, on_delete=models.PROTECT, related_name="claims")
    payer = models.ForeignKey(Payer, on_delete=models.PROTECT, related_name="claims")
    amount_kes = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
    )
    status = models.CharField(
        max_length=10,
        choices=Status.choices,
        default=Status.SUBMITTED,
        db_index=True,  # the API filters by status
    )
    submitted_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-submitted_at"]
        constraints = [
            # Enforced by PostgreSQL too, not only by Django validation.
            models.CheckConstraint(condition=Q(amount_kes__gt=0), name="claim_amount_positive"),
        ]

    def __str__(self):
        return self.claim_number
