"""Tests for the ACEest_Fitness.py entry point used by gunicorn."""

import importlib
import sys


def load_entrypoint(monkeypatch, tmp_path):
    monkeypatch.setenv("ACEEST_DB", str(tmp_path / "entry.db"))
    sys.modules.pop("ACEest_Fitness", None)
    return importlib.import_module("ACEest_Fitness")


def test_entrypoint_exposes_wsgi_app(monkeypatch, tmp_path):
    module = load_entrypoint(monkeypatch, tmp_path)
    response = module.app.test_client().get("/health")
    assert response.status_code == 200
    assert response.get_json()["status"] == "ok"


def test_entrypoint_uses_database_from_environment(monkeypatch, tmp_path):
    module = load_entrypoint(monkeypatch, tmp_path)
    assert module.app.config["DATABASE"] == str(tmp_path / "entry.db")
    assert (tmp_path / "entry.db").exists()


def test_entrypoint_version_matches_app(monkeypatch, tmp_path):
    from app import APP_VERSION

    module = load_entrypoint(monkeypatch, tmp_path)
    assert module.__version__ == APP_VERSION
