"""HackFusion 2026 event portal API (application tier)."""
import hmac
import os
import re
import socket
import time
from functools import wraps

import psycopg
from flask import Flask, g, jsonify, request
from itsdangerous import BadSignature, URLSafeTimedSerializer
from prometheus_client import (
    CONTENT_TYPE_LATEST,
    Counter,
    Gauge,
    Histogram,
    generate_latest,
)

import db

TRACKS = ("Cloud & DevOps", "Applied AI & RAG", "Cybersecurity")
MAX_MEMBERS = 5
SESSION_COOKIE = "hackfusion_session"
SESSION_SECONDS = 8 * 60 * 60
EMAIL_PATTERN = re.compile(r"[^@\s]{1,64}@[^@\s.]+(?:\.[^@\s.]+)+")
STARTED_AT = time.time()

REQUESTS = Counter(
    "http_requests_total", "HTTP requests handled", ["method", "route", "status"]
)
LATENCY = Histogram(
    "http_request_duration_seconds", "HTTP response time in seconds", ["route"]
)
DATABASE_UP = Gauge("database_up", "1 when the database answers, otherwise 0")
TEAMS = Gauge("hackfusion_teams", "Registered teams", ["track"])


def error(message, status):
    return jsonify(error=message), status


def validate_team(data):
    """Check a registration. Returns (clean values, error message)."""
    if not isinstance(data, dict):
        return None, "Send the team as a JSON object."
    name = str(data.get("name", "")).strip()
    email = str(data.get("lead_email", "")).strip().lower()
    track = data.get("track")
    members = data.get("members", 1)
    if not 3 <= len(name) <= 60:
        return None, "Team name must be 3 to 60 characters."
    if len(email) > 254 or not EMAIL_PATTERN.fullmatch(email):
        return None, "Enter a valid email address for the team lead."
    if track not in TRACKS:
        return None, "Choose one of the listed tracks."
    if isinstance(members, bool) or not isinstance(members, int):
        return None, "Members must be a whole number."
    if not 1 <= members <= MAX_MEMBERS:
        return None, f"A team can have 1 to {MAX_MEMBERS} members."
    return (name, email, track, members), None


def team_json(row):
    return {**row, "created_at": row["created_at"].isoformat()}


def create_app():
    # Other sites cannot act for a logged-in organizer: the session cookie is
    # SameSite=Strict and the API accepts JSON only.
    app = Flask(__name__)  # NOSONAR
    signer = URLSafeTimedSerializer(os.environ["SECRET_KEY"], salt="session")
    admin_user = os.environ.get("ADMIN_USER", "admin")
    admin_password = os.environ["ADMIN_PASSWORD"]
    secure_cookie = os.environ.get("COOKIE_SECURE", "false").lower() == "true"

    def current_user():
        try:
            return signer.loads(
                request.cookies.get(SESSION_COOKIE, ""), max_age=SESSION_SECONDS
            )
        except BadSignature:
            return None

    def login_required(view):
        @wraps(view)
        def wrapper(*args, **kwargs):
            if current_user() is None:
                return error("Please log in first.", 401)
            return view(*args, **kwargs)

        return wrapper

    @app.before_request
    def start_timer():
        g.started = time.perf_counter()

    @app.after_request
    def record_metrics(response):
        route = request.url_rule.rule if request.url_rule else "unknown"
        if route != "/metrics":
            REQUESTS.labels(request.method, route, response.status_code).inc()
            LATENCY.labels(route).observe(time.perf_counter() - g.started)
        return response

    @app.errorhandler(psycopg.OperationalError)
    def database_down(_exc):
        return error("The database is not available. Try again shortly.", 503)

    @app.get("/api/live")
    def live():
        """Liveness: the process is running."""
        return jsonify(status="ok")

    @app.get("/api/health")
    def health():
        """Readiness: the process is running and can reach the database."""
        up = db.ping()
        DATABASE_UP.set(int(up))
        return (
            jsonify(status="ok" if up else "degraded", database="up" if up else "down"),
            200 if up else 503,
        )

    @app.get("/api/status")
    def status():
        return jsonify(
            message="All three tiers are connected",
            version=os.environ.get("APP_VERSION", "dev"),
            served_by=socket.gethostname(),
            uptime_seconds=int(time.time() - STARTED_AT),
            database="up" if db.ping() else "down",
        )

    @app.post("/api/login")
    def login():
        data = request.get_json(silent=True)
        data = data if isinstance(data, dict) else {}
        user_ok = hmac.compare_digest(
            str(data.get("username", "")).encode(), admin_user.encode()
        )
        password_ok = hmac.compare_digest(
            str(data.get("password", "")).encode(), admin_password.encode()
        )
        if not (user_ok and password_ok):
            return error("Wrong username or password.", 401)
        response = jsonify(username=admin_user)
        response.set_cookie(
            SESSION_COOKIE,
            signer.dumps(admin_user),
            max_age=SESSION_SECONDS,
            httponly=True,
            samesite="Strict",
            secure=secure_cookie,
        )
        return response

    @app.post("/api/logout")
    def logout():
        response = jsonify(status="logged out")
        response.delete_cookie(
            SESSION_COOKIE, httponly=True, samesite="Strict", secure=secure_cookie
        )
        return response

    @app.get("/api/me")
    @login_required
    def me():
        return jsonify(username=current_user())

    @app.get("/api/stats")
    def stats():
        return jsonify(tracks=db.stats())

    @app.get("/api/teams")
    @login_required
    def teams():
        return jsonify(teams=[team_json(row) for row in db.list_teams()])

    @app.post("/api/teams")
    def create_team():
        values, problem = validate_team(request.get_json(silent=True))
        if problem:
            return error(problem, 400)
        try:
            row = db.add_team(*values)
        except psycopg.errors.UniqueViolation:
            return error("A team with this name is already registered.", 409)
        return jsonify(team=team_json(row)), 201

    @app.delete("/api/teams/<int:team_id>")
    @login_required
    def remove_team(team_id):
        if not db.delete_team(team_id):
            return error("That team does not exist.", 404)
        return jsonify(deleted=team_id)

    @app.get("/metrics")
    def metrics():
        """Read by Prometheus. Not exposed through the frontend proxy."""
        up = db.ping()
        DATABASE_UP.set(int(up))
        if up:
            counts = {row["track"]: row["teams"] for row in db.stats()}
            for track in TRACKS:
                TEAMS.labels(track).set(counts.get(track, 0))
        return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}

    return app
