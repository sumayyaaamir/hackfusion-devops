"""Take the screenshots used in the project report.

    capture.py term  <output.txt> <image.png> <title>   real command output, drawn as a terminal
    capture.py page  <url> <image.png> [seconds]        a web page
    capture.py sonar <url> <folder>                     SonarQube, password in SONAR_PASSWORD
    capture.py jenkins <url> <folder>                   Jenkins, password in JENKINS_PASSWORD
"""
import html
import os
import re
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

TERMINAL = """<style>
body {{ margin: 0; background: #0b1020; width: max-content; min-width: 900px; }}
header {{ padding: 10px 18px; background: #1c2540; color: #c9d4ee; font: 600 15px sans-serif; }}
pre {{ margin: 0; padding: 16px 18px 20px; color: #e4e9f5; font: 14.5px/1.5 "DejaVu Sans Mono", monospace; }}
b {{ color: #7dd3fc; }} i {{ color: #9fb0d0; }} u {{ color: #6ee7b7; text-decoration: none; }} s {{ color: #fca5a5; text-decoration: none; }}
</style><header>{title}</header><pre>{body}</pre>"""


def colour(line):
    text = html.escape(line)
    if line.startswith("$ "):
        return f"<b>{text}</b>"
    if line.startswith("#"):
        return f"<i>{text}</i>"
    text = re.sub(r"\b(PASSED|Running|healthy|Bound|Success!?|passed)\b", r"<u>\1</u>", text)
    return re.sub(r"\b(FAILED|CRITICAL|Error)\b", r"<s>\1</s>", text)


def term(browser, source, target, title):
    lines = Path(source).read_text().replace("\r", "").rstrip().split("\n")
    lines = [re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", line)[:190] for line in lines]
    page = browser.new_page(viewport={"width": 900, "height": 200}, device_scale_factor=2)
    page.set_content(TERMINAL.format(title=html.escape(title), body="\n".join(map(colour, lines))))
    size = page.locator("body").bounding_box()
    page.set_viewport_size({"width": int(size["width"]) + 1, "height": 200})
    page.screenshot(path=target, full_page=True)


def web(browser, url, target, seconds="4"):
    page = browser.new_page(viewport={"width": 1440, "height": 900})
    page.goto(url, wait_until="load")
    page.wait_for_timeout(float(seconds) * 1000)
    page.screenshot(path=target)


def sonar(browser, url, folder):
    page = browser.new_page(viewport={"width": 1440, "height": 1000})
    page.goto(f"{url}/sessions/new")
    page.locator("input:not([type=password]):not([type=hidden])").first.fill("admin")
    page.locator("input[type=password]").fill(os.environ["SONAR_PASSWORD"])
    page.locator("input[type=password]").press("Enter")
    page.wait_for_url(lambda address: "sessions" not in address)
    pages = {
        "sonar-overview": "dashboard?id=hackfusion&codeScope=overall",
        "sonar-issues": "project/issues?id=hackfusion&resolved=false",
        "sonar-measures": "component_measures?id=hackfusion&metric=coverage",
    }
    for name, path in pages.items():
        page.goto(f"{url}/{path}")
        page.wait_for_timeout(5000)
        # Close welcome pop-ups so they do not cover the page.
        for label in ("Got it", "Dismiss", "Later", "Skip"):
            button = page.get_by_role("button", name=label)
            if button.count():
                button.first.click()
        page.screenshot(path=f"{folder}/{name}.png")


def jenkins(browser, url, folder):
    page = browser.new_page(viewport={"width": 1440, "height": 900})
    page.goto(f"{url}/login")
    page.locator("input[name=j_username]").fill("admin")
    page.locator("input[name=j_password]").fill(os.environ["JENKINS_PASSWORD"])
    page.locator("button[name=Submit]").click()
    page.wait_for_load_state()
    pages = {"job": "job/hackfusion/", "stages": "job/hackfusion/1/stages/", "tests": "job/hackfusion/1/testReport/"}
    for name, path in pages.items():
        page.goto(f"{url}/{path}")
        page.wait_for_timeout(5000)
        page.screenshot(path=f"{folder}/jenkins-{name}.png")


if __name__ == "__main__":
    action, *arguments = sys.argv[1:]
    with sync_playwright() as playwright:
        chromium = playwright.chromium.launch()
        {"term": term, "page": web, "sonar": sonar, "jenkins": jenkins}[action](chromium, *arguments)
