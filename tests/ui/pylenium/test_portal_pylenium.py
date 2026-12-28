"""Smoke test in Pylenium: open the home page and walk to the registration form."""
import os

BASE_URL = os.environ.get("BASE_URL", "http://localhost:8080")


def test_home_page_leads_to_registration(py):
    py.visit(BASE_URL)
    assert py.should().contain_title("HackFusion 2026")
    assert py.find("[data-track]").should().have_length(3)
    py.get(".hero .btn").click()
    assert py.should().contain_url("/register")
    assert py.get("h1").should().have_text("Register your team")
