"""Require HTTP 200 from the container, without following redirects."""
import sys
import time
from http.client import HTTPConnection


def check(port, attempts=20):
    for attempt in range(attempts):
        conn = HTTPConnection("127.0.0.1", port, timeout=2)
        try:
            conn.request("GET", "/health")
            status = conn.getresponse().status
            if status == 200:
                print("GET /health returned 200")
                return
            error = f"HTTP {status}"
        except (OSError, ConnectionError) as exc:
            error = str(exc)
        finally:
            conn.close()
        if attempt + 1 < attempts:
            time.sleep(1)
    raise SystemExit(f"Health check failed: {error}")


if __name__ == "__main__":
    check(int(sys.argv[1]))
