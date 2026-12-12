"""Small demo service deployed by the GitOps platform.

Exposes /health (liveness/readiness), / (JSON greeting) and /metrics (Prometheus).
"""
import os
import time

from flask import Flask, Response, jsonify
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

app = Flask(__name__)

REQUESTS = Counter("app_requests_total", "HTTP requests", ["path", "status"])
LATENCY = Histogram("app_request_seconds", "Request latency in seconds", ["path"])

VERSION = os.getenv("APP_VERSION", "dev")
ENVIRONMENT = os.getenv("APP_ENV", "local")


@app.before_request
def _start_timer():
    from flask import g, request
    g.start = time.perf_counter()
    g.path = request.path


@app.after_request
def _record(response):
    from flask import g
    if getattr(g, "path", None) != "/metrics":
        LATENCY.labels(g.path).observe(time.perf_counter() - g.start)
        REQUESTS.labels(g.path, str(response.status_code)).inc()
    return response


@app.get("/")
def index():
    return jsonify(service="sample-app", version=VERSION, environment=ENVIRONMENT)


@app.get("/health")
def health():
    return jsonify(status="ok")


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)


if __name__ == "__main__":
    # local dev only; in the container gunicorn binds the port
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "8080")))  # nosec B104
