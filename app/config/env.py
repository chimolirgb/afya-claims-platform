"""Read configuration from environment variables, failing fast when it is missing."""

import os

from django.core.exceptions import ImproperlyConfigured

TRUE_VALUES = {"1", "true", "yes", "on"}


def env_str(name, default=None, *, required=False):
    """Return a string variable; raise ImproperlyConfigured if required and missing."""
    value = os.environ.get(name)
    if value:
        return value
    if required:
        raise ImproperlyConfigured(f"Environment variable {name} is required but not set.")
    return default


def env_bool(name, default=False):
    """True for 1/true/yes/on (any case); default when unset."""
    value = os.environ.get(name)
    if value is None:
        return default
    return value.strip().lower() in TRUE_VALUES


def env_list(name, default=""):
    """Comma-separated list with whitespace stripped and empty items dropped."""
    raw = os.environ.get(name, default)
    return [item.strip() for item in raw.split(",") if item.strip()]
