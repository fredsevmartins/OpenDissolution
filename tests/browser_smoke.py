"""End-to-end checks against the locally running Shiny app; development only."""
import os
from pathlib import Path
import re
import time
import urllib.request
import zipfile
from html.parser import HTMLParser

from playwright.sync_api import sync_playwright, expect

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "outputs"
OUT.mkdir(exist_ok=True)
URL = "http://127.0.0.1:3838"
for attempt in range(45):
    try:
        urllib.request.urlopen(URL, timeout=2).close()
        break
    except OSError:
        time.sleep(1)
else:
    raise RuntimeError("Application did not start within 45 seconds")


def choose(page, element, value):
    page.evaluate("""({id, value}) => {
      const el = document.getElementById(id);
      if (el.selectize) el.selectize.setValue(value);
      else { el.value = value; el.dispatchEvent(new Event('change', {bubbles:true})); }
    }""", {"id": element, "value": value})


def check_report(path, figures):
    class Audit(HTMLParser):
        def __init__(self):
            super().__init__()
            self.figures = 0
            self.ids = []
            self.references = []
        def handle_starttag(self, tag, attrs):
            attrs = dict(attrs)
            if tag == "svg":
                self.figures += 1
                assert attrs.get("role") == "img"
            if "id" in attrs:
                self.ids.append(attrs["id"])
            for key in ("href", "xlink:href"):
                if attrs.get(key, "").startswith("#"):
                    self.references.append(attrs[key][1:])
    report = path.read_text()
    audit = Audit()
    audit.feed(report)
    assert audit.figures == figures
    assert len(audit.ids) == len(set(audit.ids))
    assert set(audit.references) <= set(audit.ids)
    assert "Kinetic diagnostics: Reference" in report and "Kinetic diagnostics: Test" in report


with sync_playwright() as p:
    executable = os.environ.get("OPENDISSOLUTION_BROWSER")
    browser = p.chromium.launch(executable_path=executable, headless=True,
                                args=["--no-sandbox", "--disable-dev-shm-usage"])
    context = browser.new_context(accept_downloads=True, viewport={"width": 1440, "height": 1000})
    page = context.new_page()
    page_errors = []
    page.on("pageerror", lambda error: page_errors.append(str(error)))
    page.goto(URL)
    expect(page.locator("html")).to_have_attribute("lang", "en")
    expect(page.locator("#status")).to_contain_text("Configure the study", timeout=30000)
    page.locator("summary").filter(has_text="Statistical settings").click()
    page.locator("#iterations").fill("100")
    page.locator("#iterations").press("Tab")
    page.locator("#source input[value=upload]").check()
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Upload the dissolution profiles CSV file.")
    expect(page.locator("#status [role=alert]")).to_be_visible()
    expect(page.locator("#report")).to_have_count(0)
    choose(page, "mode", "raw")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Upload the sample signals CSV file.")
    page.locator("#samples").set_input_files(str(ROOT / "data/raw/samples.csv"))
    expect(page.locator("#samples_progress")).to_contain_text("Upload complete")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Upload the calibration standards CSV file.")
    page.locator("#calibration").set_input_files(str(ROOT / "data/raw/calibration.csv"))
    expect(page.locator("#calibration_progress")).to_contain_text("Upload complete")
    page.locator("summary").filter(has_text="Protocol and experimental conditions").click()
    page.locator("#protocol_id").fill("OD-browser")
    page.locator("#protocol_volume_ml").fill("850")
    page.locator("#protocol_volume_ml").press("Tab")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("User-supplied data", timeout=60000)
    with page.expect_download() as info:
        page.locator("#report").click()
    info.value.save_as(str(OUT / "browser-raw-report.html"))
    check_report(OUT / "browser-raw-report.html", 4)
    raw_html = (OUT / "browser-raw-report.html").read_text()
    assert "Standard-level calibration diagnostics" in raw_html
    assert "OD-browser" in raw_html and "Protocol vessel volume (850 mL)" in raw_html
    page.locator("a[data-value='Kinetics']").click()
    expect(page.locator("#kinetic_plot img")).to_be_visible()
    previous_plot = page.locator("#kinetic_plot img").get_attribute("src")
    choose(page, "kinetic_product", "Test")
    expect(page.locator("#kinetic_plot img")).not_to_have_attribute("src", previous_plot)
    expect(page.locator("#status")).to_contain_text("User-supplied data")
    page.screenshot(path=str(OUT / "app-kinetics.png"), full_page=True)
    page.locator("#source input[value=example]").check()
    choose(page, "mode", "profiles")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Implemented checks met", timeout=60000)
    page.locator("a[data-value='Profiles']").click()
    page.screenshot(path=str(OUT / "app-desktop.png"), full_page=True)
    page.locator("a[data-value='Comparison']").click()
    expect(page.locator("#factors")).to_contain_text(re.compile(r"78\.428"))
    with page.expect_download() as info:
        page.locator("#report").click()
    info.value.save_as(str(OUT / "browser-report.html"))
    check_report(OUT / "browser-report.html", 3)
    with page.expect_download() as info:
        page.locator("#bundle").click()
    bundle = info.value
    second_page = context.new_page()
    second_page.goto(URL)
    expect(second_page.locator("#status")).to_contain_text("Configure the study")
    second_page.locator("#analyze").click()
    expect(second_page.locator("#status")).to_contain_text("Implemented checks met", timeout=60000)
    second_page.close()
    expect(page.locator("#bundle")).to_be_visible()
    page.locator("#analyze").click()
    bundle.save_as(str(OUT / "browser-results.zip"))
    with zipfile.ZipFile(OUT / "browser-results.zip") as archive:
        assert {"report.html", "validated_input.csv", "analysis_settings.csv"} <= set(archive.namelist())
    page.locator("#title").fill("Inputs changed")
    page.locator("#title").press("Tab")
    expect(page.locator("#status")).to_contain_text("Inputs changed")
    expect(page.locator("#report")).to_have_count(0)
    page.locator("#source input[value=upload]").check()
    invalid = OUT / "browser-invalid.csv"
    invalid.write_text("product,batch,unit,time_min,wrong\nR,B,U,5,10\nT,B,U,5,10\n")
    page.locator("#samples").set_input_files(str(invalid))
    expect(page.locator("#samples_progress")).to_contain_text("Upload complete")
    page.wait_for_function("document.querySelector('#reference').value === 'R'")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Required columns", timeout=30000)
    page.locator("#samples").set_input_files(str(ROOT / "data/example_profiles.csv"))
    expect(page.locator("#samples_progress")).to_contain_text("Upload complete")
    page.wait_for_function("document.querySelector('#reference').value === 'Reference'")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("User-supplied data", timeout=60000)
    page.locator("a[data-value='Comparison']").click()
    for scenario, expected_f2, checks in (
        ("slow", "32.711", "Implemented checks met"),
        ("variable", "62.545", "Implemented checks not met"),
    ):
        page.locator("#samples").set_input_files(str(ROOT / f"data/example_{scenario}.csv"))
        expect(page.locator("#status")).to_contain_text("Inputs changed")
        page.locator("#analyze").click()
        expect(page.locator("#status")).to_contain_text(checks, timeout=60000)
        expect(page.locator("#factors")).to_contain_text(expected_f2)
    expect(page.locator("#cv_details")).to_contain_text("48.150")
    expect(page.locator("#cv_details")).to_contain_text("20.000")
    page.locator("#source input[value=example]").check()
    choose(page, "mode", "raw")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Implemented checks met", timeout=60000)
    page.locator("a[data-value='Quantification']").click()
    expect(page.locator("#calibration_metrics")).to_contain_text(re.compile(r"0\.012"), timeout=30000)
    page.locator("summary").filter(has_text="Optional analytical propagation").click()
    page.locator("#mc").check()
    page.locator("#mc_draws").fill("100")
    page.locator("#dose_cv").fill("1")
    page.locator("#dose_cv").press("Tab")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Implemented checks met", timeout=60000)
    page.locator("a[data-value='Analytical uncertainty']").click()
    expect(page.locator("#mc_summary")).to_contain_text("2027", timeout=30000)
    page.set_viewport_size({"width": 390, "height": 844})
    page.screenshot(path=str(OUT / "app-mobile.png"), full_page=True)
    assert page.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1")
    assert not page_errors, page_errors
    browser.close()

print("Browser: missing-file recovery, diagnostics, example, valid/invalid uploads, stale results, HTML, ZIP, raw mode, and mobile layout passed.")
