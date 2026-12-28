import os
import secrets
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

os.environ.setdefault("DB_PASSWORD", "hackfusion")
os.environ["SECRET_KEY"] = secrets.token_hex(16)
os.environ["ADMIN_USER"] = "admin"
os.environ["ADMIN_PASSWORD"] = secrets.token_hex(8)

import db  # noqa: E402
from app import create_app  # noqa: E402

SCHEMA = Path(__file__).resolve().parents[2] / "database" / "init.sql"


@pytest.fixture(scope="session")
def schema():
    with db.connect() as conn:
        conn.execute(SCHEMA.read_text())


@pytest.fixture
def client(schema):
    with db.connect() as conn:
        conn.execute("TRUNCATE teams RESTART IDENTITY")
    return create_app().test_client()


@pytest.fixture
def admin(client):
    response = client.post(
        "/api/login",
        json={"username": "admin", "password": os.environ["ADMIN_PASSWORD"]},
    )
    assert response.status_code == 200
    return client
