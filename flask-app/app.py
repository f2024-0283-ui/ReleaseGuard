
import os
import time

from flask import Flask, jsonify, render_template_string, Response
from prometheus_client import (
    Counter,
    Histogram,
    generate_latest,
    CONTENT_TYPE_LATEST
)

app = Flask(__name__)

# Application version
APP_VERSION = os.getenv("APP_VERSION", "1.0.0")

# Prometheus metrics
REQUEST_COUNT = Counter(
    "flask_http_requests_total",
    "Total number of HTTP requests",
    ["method", "endpoint", "status"]
)

REQUEST_LATENCY = Histogram(
    "flask_http_request_duration_seconds",
    "HTTP request processing time",
    ["endpoint"]
)

# Store request start time
@app.before_request
def start_timer():
    from flask import request, g
    g.start_time = time.time()


@app.after_request
def record_metrics(response):
    from flask import request, g

    if request.path != "/metrics":
        duration = time.time() - g.start_time

        REQUEST_COUNT.labels(
            method=request.method,
            endpoint=request.path,
            status=response.status_code
        ).inc()

        REQUEST_LATENCY.labels(
            endpoint=request.path
        ).observe(duration)

    return response


# Homepage
@app.route("/")
def home():
    return render_template_string("""
    <!DOCTYPE html>
    <html>
    <head>
        <title>DevOps Flask Application</title>
        <style>
            body {
                font-family: Arial, sans-serif;
                text-align: center;
                background-color: #f4f4f4;
                padding: 50px;
            }
            .container {
                background: white;
                padding: 30px;
                border-radius: 10px;
                max-width: 550px;
                margin: auto;
            }
            .status {
                color: green;
                font-weight: bold;
            }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>DevOps Flask Application</h1>
            <h3>Application Status:
                <span class="status">Running</span>
            </h3>
            <p>Version: {{ version }}</p>
            <p>Welcome to our DevOps project!</p>
        </div>
    </body>
    </html>
    """, version=APP_VERSION)


# Health endpoint
@app.route("/health")
def health():
    return jsonify({
        "status": "healthy",
        "message": "Application is running successfully"
    }), 200


# Version endpoint
@app.route("/version")
def version():
    return jsonify({
        "version": APP_VERSION
    }), 200


# Metrics endpoint
@app.route("/metrics")
def metrics():
    return Response(
        generate_latest(),
        mimetype=CONTENT_TYPE_LATEST
    )


# Run application
if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)
