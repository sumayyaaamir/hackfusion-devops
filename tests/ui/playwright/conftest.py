import os
import re
import uuid
from pathlib import Path

import pytest
from playwright.sync_api import expect

SHOTS = Path(os.environ.get("SCREENSHOT_DIR", "test-results/screens"))


@pytest.fixture(scope="session")
def base_url():
    return os.environ.get("BASE_URL", "http://localhost:8080")


@pytest.fixture(scope="session")
def browser_context_args(browser_context_args):
    return {**browser_context_args, "viewport": {"width": 1280, "height": 800}}


@pytest.fixture
def shot(page):
    """Save a screenshot of the current screen for the report."""

    def save(name):
        SHOTS.mkdir(parents=True, exist_ok=True)
        page.screenshot(path=SHOTS / f"{name}.png")

    return save


@pytest.fixture
def team_name():
    return f"Team {uuid.uuid4().hex[:8]}"


@pytest.fixture
def register(page):
    def submit(name, track="Cloud & DevOps", members="4"):
        page.goto("/register")
        page.get_by_label("Team name").fill(name)
        page.get_by_label("Team lead's university email").fill("lead@example.edu")
        page.get_by_label("Track").select_option(track)
        page.get_by_label("Number of members").fill(members)
        page.get_by_role("button", name="Submit entry").click()

    return submit


@pytest.fixture
def login(page):
    def submit(password=None):
        page.goto("/login")
        page.get_by_label("Username").fill(os.environ.get("ADMIN_USER", "admin"))
        page.get_by_label("Password").fill(password or os.environ["ADMIN_PASSWORD"])
        page.get_by_role("button", name="Log in").click()

    return submit


@pytest.fixture
def logged_in(page, login):
    login()
    expect(page).to_have_url(re.compile("/dashboard$"))
    return page
