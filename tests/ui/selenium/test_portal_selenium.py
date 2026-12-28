"""The main user flow in Selenium: register a team, log in, see it in the list."""
import os
import uuid
from pathlib import Path

import pytest
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import WebDriverWait

BASE_URL = os.environ.get("BASE_URL", "http://localhost:8080")
SHOTS = Path(os.environ.get("SCREENSHOT_DIR", "test-results/screens"))


@pytest.fixture
def driver():
    options = webdriver.ChromeOptions()
    for flag in ("--headless=new", "--no-sandbox", "--disable-dev-shm-usage"):
        options.add_argument(flag)
    options.add_argument("--window-size=1280,900")
    browser = webdriver.Chrome(options=options)
    yield browser
    browser.quit()


def fill(driver, name, value):
    field = driver.find_element(By.NAME, name)
    field.clear()
    field.send_keys(value)


def submit(driver):
    driver.find_element(By.CSS_SELECTOR, "form button[type=submit]").click()


def test_register_login_and_view_list(driver):
    wait = WebDriverWait(driver, 10)
    team = f"Selenium {uuid.uuid4().hex[:8]}"

    driver.get(f"{BASE_URL}/register")
    fill(driver, "name", team)
    fill(driver, "lead_email", "selenium@example.edu")
    fill(driver, "members", "2")
    submit(driver)
    wait.until(EC.text_to_be_present_in_element((By.ID, "message"), "is registered"))

    driver.get(f"{BASE_URL}/login")
    fill(driver, "username", os.environ.get("ADMIN_USER", "admin"))
    fill(driver, "password", os.environ["ADMIN_PASSWORD"])
    submit(driver)
    wait.until(EC.url_contains("/dashboard"))
    wait.until(EC.text_to_be_present_in_element((By.ID, "teams"), team))

    SHOTS.mkdir(parents=True, exist_ok=True)
    driver.save_screenshot(str(SHOTS / "selenium-dashboard.png"))


def test_home_page_title(driver):
    driver.get(BASE_URL)
    assert driver.title == "Home | HackFusion 2026"
