"""Database access for the HackFusion portal (data tier)."""
import os

import psycopg
from psycopg.rows import dict_row


def dsn():
    """Build the connection settings from environment variables."""
    return {
        "host": os.environ.get("DB_HOST", "localhost"),
        "port": int(os.environ.get("DB_PORT", "5432")),
        "dbname": os.environ.get("DB_NAME", "hackfusion"),
        "user": os.environ.get("DB_USER", "hackfusion"),
        "password": os.environ["DB_PASSWORD"],
        "connect_timeout": 3,
    }


def connect():
    return psycopg.connect(row_factory=dict_row, **dsn())


def ping():
    """Return True when the database answers a simple query."""
    try:
        with connect() as conn:
            conn.execute("SELECT 1")
        return True
    except psycopg.Error:
        return False


def list_teams():
    with connect() as conn:
        return conn.execute(
            "SELECT id, name, lead_email, track, members, created_at "
            "FROM teams ORDER BY id DESC"
        ).fetchall()


def add_team(name, lead_email, track, members):
    with connect() as conn:
        return conn.execute(
            "INSERT INTO teams (name, lead_email, track, members) "
            "VALUES (%s, %s, %s, %s) "
            "RETURNING id, name, lead_email, track, members, created_at",
            (name, lead_email, track, members),
        ).fetchone()


def delete_team(team_id):
    with connect() as conn:
        return conn.execute("DELETE FROM teams WHERE id = %s", (team_id,)).rowcount > 0


def stats():
    """Number of teams and participants in each track."""
    with connect() as conn:
        return conn.execute(
            "SELECT track, COUNT(*) AS teams, SUM(members)::int AS participants "
            "FROM teams GROUP BY track ORDER BY track"
        ).fetchall()
