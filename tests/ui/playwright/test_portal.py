import re

from playwright.sync_api import expect


def test_home_page_shows_tracks_and_schedule(page, shot):
    page.goto("/")
    expect(page.get_by_role("heading", name="HackFusion 2026")).to_be_visible()
    expect(page.locator("[data-track]")).to_have_count(3)
    expect(page.locator(".schedule li")).to_have_count(4)
    shot("home")


def test_register_a_team(page, register, team_name, shot):
    register(team_name)
    expect(page.get_by_role("status")).to_contain_text(f"{team_name} is registered")
    shot("register-success")


def test_same_team_cannot_register_twice(page, register, team_name, shot):
    register(team_name)
    expect(page.get_by_role("status")).to_contain_text("is registered")
    register(team_name)
    expect(page.get_by_role("status")).to_contain_text("already registered")
    shot("register-duplicate")


def test_dashboard_needs_login(page):
    page.goto("/dashboard")
    expect(page).to_have_url(re.compile("/login$"))


def test_wrong_password_is_refused(page, login, shot):
    login(password="wrong-password")
    expect(page.get_by_role("status")).to_have_text("Wrong username or password.")
    shot("login-refused")


def test_login_shows_registered_team(page, register, team_name, login, shot):
    register(team_name, track="Cybersecurity", members="3")
    expect(page.get_by_role("status")).to_contain_text("is registered")
    login()
    row = page.get_by_role("row", name=re.compile(team_name))
    expect(row).to_contain_text("Cybersecurity")
    shot("dashboard")


def test_remove_a_team(logged_in, register, team_name):
    page = logged_in
    register(team_name)
    expect(page.get_by_role("status")).to_contain_text("is registered")
    page.goto("/dashboard")
    page.get_by_role("button", name=f"Remove {team_name}").click()
    expect(page.get_by_role("status")).to_have_text(f"{team_name} was removed.")
    expect(page.get_by_role("row", name=re.compile(team_name))).to_have_count(0)


def test_logout_ends_the_session(logged_in):
    page = logged_in
    page.get_by_role("button", name="Log out").click()
    expect(page).to_have_url(re.compile("/login$"))
    page.goto("/dashboard")
    expect(page).to_have_url(re.compile("/login$"))


def test_status_page_shows_three_healthy_tiers(page, shot):
    page.goto("/status")
    for tier in ("#frontend", "#backend", "#database"):
        expect(page.locator(tier)).to_have_text("Up")
    shot("status")


def test_team_name_is_shown_as_text_not_html(logged_in, register, team_name):
    page = logged_in
    name = f"<img src=x> {team_name}"
    register(name)
    expect(page.get_by_role("status")).to_contain_text("is registered")
    page.goto("/dashboard")
    expect(page.get_by_role("cell", name=name, exact=True)).to_be_visible()
    expect(page.locator("#teams img")).to_have_count(0)
