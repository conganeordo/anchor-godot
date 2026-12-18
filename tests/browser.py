"""Load both real Godot exports in Chromium and require native pose evaluation."""
import http.server
import os
import threading
from pathlib import Path
from playwright.sync_api import sync_playwright


class Server(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        if self.path.startswith("/Threads/"):
            self.send_header("Cross-Origin-Opener-Policy", "same-origin")
            self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()


os.chdir("output")
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Server)
threading.Thread(target=server.serve_forever, daemon=True).start()
with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.environ["CHROME_BIN"],
        args=["--enable-unsafe-swiftshader", "--use-angle=swiftshader"])
    for name in ["Web", "Threads"]:
        page = browser.new_page()
        errors = []
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.on("console", lambda msg: print(msg.text[:500], flush=True))
        try:
            with page.expect_console_message(
                predicate=lambda msg: "ANCHOR_PLAYBACK_OK Web" in msg.text, timeout=65000
            ):
                page.goto(f"http://127.0.0.1:{server.server_port}/{name}/index.html")
            assert page.evaluate("crossOriginIsolated") == (name == "Threads")
            assert not errors, errors
            print("PASS", name)
        finally:
            print(errors)
            page.screenshot(path=f"{name}.png")
            page.close()
    browser.close()
server.shutdown()
