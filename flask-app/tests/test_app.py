
import pytest

from app import app


@pytest.fixture
def client():
    app.config["TESTING"] = True

    with app.test_client() as client:
        yield client


def test_homepage(client):
    response = client.get("/")

    assert response.status_code == 200
    assert b"DevOps Flask Application" in response.data
    assert b"1.0.0" in response.data


def test_health(client):
    response = client.get("/health")

    assert response.status_code == 200

    data = response.get_json()

    assert data["status"] == "healthy"


def test_version(client):
    response = client.get("/version")

    assert response.status_code == 200

    data = response.get_json()

    assert data["version"] == "1.0.0"


def test_metrics(client):
    response = client.get("/metrics")

    assert response.status_code == 200
    assert b"flask_http_requests_total" in response.data
    assert b"flask_http_request_duration_seconds" in response.data
