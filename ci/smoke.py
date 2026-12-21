"""Check the running ReleaseGuard container from the host."""
import json
import sys
from http.client import HTTPConnection


def get(port, path):
    connection = HTTPConnection("127.0.0.1", port, timeout=5)
    try:
        connection.request("GET", path)
        response = connection.getresponse()
        if response.status != 200:
            raise SystemExit(f"{path} returned HTTP {response.status}")
        return response.read().decode()
    finally:
        connection.close()


def check(port, expected_version=None):
    if json.loads(get(port, "/health")).get("status") != "healthy":
        raise SystemExit("Flask reported an unhealthy status")
    version = json.loads(get(port, "/version")).get("version")
    if not version or (expected_version and version != expected_version):
        raise SystemExit(f"Unexpected version {version}, expected {expected_version}")
    get(port, "/")
    if "flask_http_requests_total" not in get(port, "/metrics"):
        raise SystemExit("Missing Flask request counter")
    print(f"ReleaseGuard {version} passed health, version, homepage and metrics checks")


if __name__ == "__main__":
    check(int(sys.argv[1]), sys.argv[2] if len(sys.argv) > 2 else None)
