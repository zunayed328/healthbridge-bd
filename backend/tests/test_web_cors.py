"""Which websites may call the API from a browser."""

import pytest
from fastapi.testclient import TestClient

from app.main import app


def _preflight(origin: str):
    return TestClient(app).options(
        "/api/v1/auth/login",
        headers={
            "Origin": origin,
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "authorization,content-type",
        },
    )


@pytest.mark.parametrize(
    "origin",
    [
        "http://localhost:3000",
        "http://localhost:53211",
        "http://127.0.0.1:8080",
        "https://healthbridge-bd.vercel.app",
        "https://healthbridge-bd.netlify.app",
        "https://healthbridge-bd.pages.dev",
        "https://preview-1.healthbridge-bd.pages.dev",
    ],
)
def test_web_app_hosts_may_call_the_api(origin):
    response = _preflight(origin)
    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == origin


@pytest.mark.parametrize(
    "origin",
    [
        "https://example.com",
        "http://healthbridge-bd.vercel.app",
        "https://vercel.app",
        "https://evilvercel.app",
        "https://demo.vercel.app.example.com",
        "https://demo.netlify.app:8443",
        "http://localhost.example.com",
        "http://localhost:3000.example.com",
    ],
)
def test_look_alike_origins_are_refused(origin):
    response = _preflight(origin)
    assert response.status_code == 400
    assert "access-control-allow-origin" not in response.headers
