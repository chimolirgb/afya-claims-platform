import os
import subprocess
import sys
from pathlib import Path

import pytest
from django.core.exceptions import ImproperlyConfigured

from config.env import env_bool, env_list, env_str

APP_DIR = Path(__file__).resolve().parents[2]


@pytest.mark.parametrize("value", ["1", "true", "TRUE", "yes", "On"])
def test_env_bool_truthy_values(monkeypatch, value):
    monkeypatch.setenv("FLAG", value)
    assert env_bool("FLAG") is True


@pytest.mark.parametrize("value", ["0", "false", "no", ""])
def test_env_bool_falsy_values(monkeypatch, value):
    monkeypatch.setenv("FLAG", value)
    assert env_bool("FLAG", default=True) is False


def test_env_list_strips_and_drops_empty(monkeypatch):
    monkeypatch.setenv("HOSTS", " a, ,b ")
    assert env_list("HOSTS") == ["a", "b"]


def test_env_str_required_missing_raises(monkeypatch):
    monkeypatch.delenv("MUST_EXIST", raising=False)
    with pytest.raises(ImproperlyConfigured, match="MUST_EXIST"):
        env_str("MUST_EXIST", required=True)


def test_env_str_returns_default(monkeypatch):
    monkeypatch.delenv("OPTIONAL", raising=False)
    assert env_str("OPTIONAL", default="fallback") == "fallback"


def test_production_refuses_to_start_without_secret_key():
    """With DEBUG off and no DJANGO_SECRET_KEY, Django must not boot at all."""
    env = {k: v for k, v in os.environ.items() if k != "DJANGO_SECRET_KEY"}
    env["DJANGO_DEBUG"] = "false"
    result = subprocess.run(  # noqa: S603 - fixed command, no user input
        [sys.executable, "manage.py", "check"],
        cwd=APP_DIR,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    assert result.returncode != 0
    assert "DJANGO_SECRET_KEY" in result.stderr
