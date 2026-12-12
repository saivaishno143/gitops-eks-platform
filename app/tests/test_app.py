from app import app


def client():
    app.config.update(TESTING=True)
    return app.test_client()


def test_health():
    r = client().get("/health")
    assert r.status_code == 200
    assert r.get_json() == {"status": "ok"}


def test_index_reports_version_and_env():
    body = client().get("/").get_json()
    assert body["service"] == "sample-app"
    assert {"version", "environment"} <= body.keys()


def test_metrics_exposes_request_counter():
    c = client()
    c.get("/")
    r = c.get("/metrics")
    assert r.status_code == 200
    assert b"app_requests_total" in r.data
