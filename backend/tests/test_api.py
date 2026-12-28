import pytest

import db

TEAM = {
    "name": "CloudBuilders",
    "lead_email": "lead@example.edu",
    "track": "Cloud & DevOps",
    "members": 4,
}


def test_health_reports_database_up(client):
    response = client.get("/api/health")
    assert response.status_code == 200
    assert response.json == {"status": "ok", "database": "up"}


def test_health_reports_database_down(client, monkeypatch):
    monkeypatch.setenv("DB_PORT", "1")
    response = client.get("/api/health")
    assert response.status_code == 503
    assert response.json["database"] == "down"


def test_liveness_does_not_need_the_database(client, monkeypatch):
    monkeypatch.setenv("DB_PORT", "1")
    assert client.get("/api/live").status_code == 200


def test_requests_fail_cleanly_when_database_is_down(client, monkeypatch):
    monkeypatch.setenv("DB_PORT", "1")
    response = client.get("/api/stats")
    assert response.status_code == 503
    assert "not available" in response.json["error"]


def test_status_shows_all_tiers(client):
    body = client.get("/api/status").json
    assert body["database"] == "up"
    assert body["served_by"]


def test_register_team_then_list_it(admin):
    created = admin.post("/api/teams", json=TEAM)
    assert created.status_code == 201
    teams = admin.get("/api/teams").json["teams"]
    assert [team["name"] for team in teams] == ["CloudBuilders"]


def test_duplicate_team_name_is_rejected(client):
    client.post("/api/teams", json=TEAM)
    again = client.post("/api/teams", json={**TEAM, "name": "cloudbuilders"})
    assert again.status_code == 409


@pytest.mark.parametrize(
    "change",
    [
        {"name": "ab"},
        {"name": "x" * 61},
        {"lead_email": "not-an-email"},
        {"track": "Cooking"},
        {"members": 0},
        {"members": 6},
        {"members": "4"},
        {"members": True},
    ],
)
def test_invalid_team_is_rejected(client, change):
    response = client.post("/api/teams", json={**TEAM, **change})
    assert response.status_code == 400
    assert response.json["error"]


def test_body_must_be_an_object(client):
    assert client.post("/api/teams", json=["x"]).status_code == 400
    assert client.post("/api/login", json=["x"]).status_code == 401


def test_team_list_needs_login(client):
    assert client.get("/api/teams").status_code == 401
    assert client.delete("/api/teams/1").status_code == 401


def test_forged_session_is_rejected(client):
    client.set_cookie("hackfusion_session", "admin.forged.value")
    assert client.get("/api/me").status_code == 401


def test_wrong_password_is_rejected(client):
    response = client.post("/api/login", json={"username": "admin", "password": "no"})
    assert response.status_code == 401


def test_login_then_logout(admin):
    assert admin.get("/api/me").json == {"username": "admin"}
    admin.post("/api/logout")
    assert admin.get("/api/me").status_code == 401


def test_delete_team(admin):
    team_id = admin.post("/api/teams", json=TEAM).json["team"]["id"]
    assert admin.delete(f"/api/teams/{team_id}").status_code == 200
    assert admin.delete(f"/api/teams/{team_id}").status_code == 404


def test_stats_count_teams_by_track(client):
    client.post("/api/teams", json=TEAM)
    client.post("/api/teams", json={**TEAM, "name": "PipelinePros", "members": 2})
    assert client.get("/api/stats").json["tracks"] == [
        {"track": "Cloud & DevOps", "teams": 2, "participants": 6}
    ]


def test_metrics_are_exposed(client):
    client.post("/api/teams", json=TEAM)
    text = client.get("/metrics").text
    assert "database_up 1.0" in text
    assert 'hackfusion_teams{track="Cloud & DevOps"} 1.0' in text
    assert "http_requests_total" in text


def test_sql_injection_is_stored_as_plain_text(admin):
    name = "x'); DROP TABLE teams;--"
    assert admin.post("/api/teams", json={**TEAM, "name": name}).status_code == 201
    assert db.list_teams()[0]["name"] == name
