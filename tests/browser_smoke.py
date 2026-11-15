"""End-to-end checks against the locally running Shiny app; development only."""
import os
from pathlib import Path
import re
import time
import urllib.request
import zipfile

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
    raise RuntimeError("Aplicação não iniciou em 45 segundos")


def choose(page, element, value):
    page.evaluate("""({id, value}) => {
      const el = document.getElementById(id);
      if (el.selectize) el.selectize.setValue(value);
      else { el.value = value; el.dispatchEvent(new Event('change', {bubbles:true})); }
    }""", {"id": element, "value": value})


with sync_playwright() as p:
    executable = os.environ.get("OPENDISSOLUTION_BROWSER")
    browser = p.chromium.launch(executable_path=executable, headless=True,
                                args=["--no-sandbox", "--disable-dev-shm-usage"])
    context = browser.new_context(accept_downloads=True, viewport={"width": 1440, "height": 1000})
    page = context.new_page()
    page_errors = []
    page.on("pageerror", lambda error: page_errors.append(str(error)))
    page.goto(URL)
    expect(page.locator("#status")).to_contain_text("Configure o estudo", timeout=30000)
    page.locator("summary").filter(has_text="Configurações estatísticas").click()
    page.locator("#iterations").fill("100")
    page.locator("#iterations").press("Tab")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Verificações implementadas atendidas", timeout=60000)
    page.screenshot(path=str(OUT / "app-desktop.png"), full_page=True)
    page.locator("a[data-value='Comparação']").click()
    expect(page.locator("#factors")).to_contain_text(re.compile(r"78[.,]428"))
    with page.expect_download() as info:
        page.locator("#report").click()
    info.value.save_as(str(OUT / "browser-report.html"))
    assert "<svg" in (OUT / "browser-report.html").read_text()
    with page.expect_download() as info:
        page.locator("#bundle").click()
    info.value.save_as(str(OUT / "browser-results.zip"))
    with zipfile.ZipFile(OUT / "browser-results.zip") as archive:
        assert {"report.html", "validated_input.csv", "analysis_settings.csv"} <= set(archive.namelist())
    page.locator("#title").fill("Entradas alteradas")
    page.locator("#title").press("Tab")
    expect(page.locator("#status")).to_contain_text("Entradas alteradas")
    expect(page.locator("#report")).to_have_count(0)
    page.locator("#source input[value=upload]").check()
    invalid = OUT / "browser-invalid.csv"
    invalid.write_text("product,batch,unit,time_min,wrong\nR,B,U,5,10\nT,B,U,5,10\n")
    page.locator("#samples").set_input_files(str(invalid))
    expect(page.locator("#samples_progress")).to_contain_text("Upload complete")
    page.wait_for_function("document.querySelector('#reference').value === 'R'")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Colunas obrigatórias", timeout=30000)
    page.locator("#samples").set_input_files(str(ROOT / "data/example_profiles.csv"))
    expect(page.locator("#samples_progress")).to_contain_text("Upload complete")
    page.wait_for_function("document.querySelector('#reference').value === 'Referencia'")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Dados enviados pelo usuário", timeout=60000)
    page.locator("#source input[value=example]").check()
    choose(page, "mode", "raw")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Verificações implementadas atendidas", timeout=60000)
    page.locator("a[data-value='Quantificação']").click()
    expect(page.locator("#calibration_metrics")).to_contain_text(re.compile(r"0[.,]012"), timeout=30000)
    page.locator("summary").filter(has_text="Propagação analítica opcional").click()
    page.locator("#mc").check()
    page.locator("#mc_draws").fill("100")
    page.locator("#dose_cv").fill("1")
    page.locator("#dose_cv").press("Tab")
    page.locator("#analyze").click()
    expect(page.locator("#status")).to_contain_text("Verificações implementadas atendidas", timeout=60000)
    page.locator("a[data-value='Incerteza analítica']").click()
    expect(page.locator("#mc_summary")).to_contain_text("2027", timeout=30000)
    page.set_viewport_size({"width": 390, "height": 844})
    page.screenshot(path=str(OUT / "app-mobile.png"), full_page=True)
    assert page.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1")
    assert not page_errors, page_errors
    browser.close()

print("Navegador: exemplo, upload válido/inválido, resultados desatualizados, HTML, ZIP, modo bruto e tela móvel passaram.")
