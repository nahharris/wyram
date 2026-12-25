"""Drive the real page in Chromium with a scripted client and engine.

Run from the repository root with Playwright for Python installed:

    python web/site/test/play.py

Set WYRAM_BROWSER_CHANNEL=chrome to use an installed Chrome.
"""

import http.server
import os
import re
import sys
import threading
import traceback
from pathlib import Path

from playwright.sync_api import expect, sync_playwright

ROOT = Path(__file__).resolve().parents[3]
SITE = ROOT / "web/site"
STUBS = {
    "client/client.js": SITE / "test/stubs/client.js",
    "engine/engine.js": SITE / "test/stubs/engine.js",
    "sixpeak.txt": ROOT / "native/crates/wyram_client/assets/sixpeak.txt",
}
ICON = ROOT / "native/crates/wyram_client/build.rs"
TYPES = {".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".svg": "image/svg+xml"}
FIRST = "a" * 40
SECOND = "b" * 40
WINDOWS = "https://github.com/nahharris/wyram#windows-development"
CATALOG = "Wyram couldn’t read this world’s blocks in the browser. Try again or play on Windows."
BEHIND = "This browser couldn’t keep up with the world. Try again or play on Windows."
SLOW = "Starting the world took too long. Try again or play on Windows."


class Site(http.server.ThreadingHTTPServer):
    revision = FIRST
    revisions_read = 0
    missing = frozenset()


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        name = self.path.partition("?")[0].removeprefix("/wyram/") or "index.html"
        if name in self.server.missing:
            self.send_error(404)
            return
        if name == "REVISION":
            self.server.revisions_read += 1
            body = (self.server.revision + "\n").encode()
        else:
            file = STUBS.get(name, SITE / name)
            if not self.path.startswith("/wyram/") or not file.is_file():
                self.send_error(404)
                return
            body = file.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", TYPES.get(Path(name).suffix, "text/plain"))
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        # Isolated without the service worker, so a test can also go offline.
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


class Game:
    """One fresh tab on the landing page."""

    def __init__(self, browser, site, hold_init=False, clock=False, missing=(), gpu=True, playable=True):
        site.revision = FIRST
        site.missing = frozenset(missing)
        self.site = site
        self.context = browser.new_context(viewport={"width": 960, "height": 600})
        self.page = self.context.new_page()
        self.page.on("pageerror", lambda error: self.errors.append(str(error)))
        self.errors = []
        if clock:
            self.page.clock.install()
        # The scripted client needs no adapter. The page only asks whether WebGPU exists.
        self.page.add_init_script(
            "window.wyramTest = { log: [], holdInit: %s };"
            "Object.defineProperty(navigator, 'gpu', { value: %s });"
            % ("true" if hold_init else "false", "{}" if gpu else "undefined")
        )
        self.page.goto(f"http://127.0.0.1:{site.server_port}/wyram/")
        self.play = self.page.get_by_role("button", name="Play Wyram")
        self.status = self.page.get_by_role("status")
        self.retry = self.page.locator("#retry")
        self.canvas = self.page.get_by_role("application", name="Wyram")
        self.landing = self.page.locator("#landing")
        if playable:
            expect(self.play).to_be_visible()

    def start(self):
        self.play.click()
        self.wait_for("client start")

    def log(self):
        return self.page.evaluate("wyramTest.log")

    def wait_for(self, entry):
        self.page.wait_for_function("entry => wyramTest.log.includes(entry)", arg=entry)

    def count(self, entry):
        return self.log().count(entry)

    def run(self, script):
        return self.page.evaluate(script)

    def show(self, visible):
        """What the browser does when the tab moves to the front or behind another."""
        self.page.evaluate(
            """visible => {
                Object.defineProperty(document, "hidden", { configurable: true, get: () => !visible });
                Object.defineProperty(document, "visibilityState", {
                    configurable: true,
                    get: () => (visible ? "visible" : "hidden"),
                });
                document.dispatchEvent(new Event("visibilitychange"));
            }""",
            visible,
        )

    def expect_starting(self):
        expect(self.status).to_have_text("Generating a new world…")
        expect(self.canvas).to_be_visible()
        assert (self.count("engine stop"), self.count("client stop")) == (0, 0), self.log()

    def expect_no_game(self, message):
        """The landing page explains itself and nothing of the game has run."""
        expect(self.status).to_have_text(message)
        expect(self.retry).to_have_text("Try again")
        expect(self.play).to_be_hidden()
        expect(self.canvas).to_be_hidden()
        assert self.log() == [], self.log()

    def expect_stopped(self, message, link="Try again"):
        expect(self.status).to_have_text(message)
        expect(self.retry).to_have_text(link)
        expect(self.retry).to_be_focused()
        expect(self.landing).to_be_visible()
        expect(self.canvas).to_be_hidden()
        # Whatever went wrong, the saved game on Windows stays one click away.
        windows = self.page.get_by_role("link", name="Play on Windows")
        expect(windows).to_be_visible()
        expect(windows).to_have_attribute("href", WINDOWS)
        # Exactly one shutdown each, however many ways the session ended.
        assert self.count("engine stop") == self.count("engine open") <= 1, self.log()
        assert self.count("client stop") == 1, self.log()

    def close(self):
        self.context.close()
        assert not self.errors, self.errors


def the_icon_is_the_square_that_windows_embeds(game):
    # The palette and the rows of padding are written out in both builds.
    build = ICON.read_text(encoding="utf-8")
    colors = {pixel: [int(value) for value in color.split(",")] for pixel, color in re.findall(r"b'(.)' => \[([\d, ]+)\]", build)}
    above, side = map(int, re.search(r"square\[\(y \+ (\d+)\) \* (\d+) \+ x\]", build).groups())
    assert len(colors) == 7 and side == 72, "Read the palette and padding of build.rs again"
    rows = STUBS["sixpeak.txt"].read_text(encoding="utf-8").split()
    blank = ["." * side]
    padded = blank * above + rows + blank * (side - above - len(rows))
    square = [value for row in padded for pixel in row for value in colors[pixel]]

    game.page.wait_for_function("document.querySelector('#sixpeak').src.startsWith('data:image/png')")
    drawn = game.run(
        """async () => {
            const image = document.querySelector("#sixpeak");
            await image.decode();
            const canvas = document.createElement("canvas");
            canvas.width = image.naturalWidth;
            canvas.height = image.naturalHeight;
            const context = canvas.getContext("2d");
            context.drawImage(image, 0, 0);
            return {
                size: [canvas.width, canvas.height],
                pixels: Array.from(context.getImageData(0, 0, canvas.width, canvas.height).data),
                tab: document.querySelector("link[rel=icon]").href === image.src,
            };
        }"""
    )
    assert drawn["size"] == [side, side] and drawn["tab"], drawn["size"]
    wrong = [at // 4 for at in range(0, len(square), 4) if drawn["pixels"][at : at + 4] != square[at : at + 4]]
    assert not wrong, "%d pixels differ from the Windows icon, first at %s" % (len(wrong), divmod(wrong[0], side)[::-1])


def a_browser_without_webgpu_is_told_what_the_game_needs(game):
    game.expect_no_game(
        "Wyram needs a desktop browser with WebGPU, WebAssembly, web workers and mouse capture."
        " Check that graphics acceleration is enabled."
    )
    assert game.site.revisions_read == 0


def a_site_without_its_revision_offers_no_game(game):
    game.expect_no_game("Wyram couldn’t load the game version. Check your connection and try again.")


def a_game_file_that_fails_to_load_ends_startup(game):
    game.play.click()
    game.expect_no_game("Wyram couldn’t load. Check your connection and try again.")
    expect(game.retry).to_be_focused()


def a_ready_game_takes_focus_and_needs_no_network(game):
    game.start()
    game.run("wyramTest.engine.ready()")
    assert game.site.revisions_read == 2
    expect(game.landing).to_be_visible()
    game.run("wyramTest.client.onReady()")
    expect(game.canvas).to_be_focused()
    expect(game.landing).to_be_hidden()
    assert game.site.revisions_read == 3

    game.context.set_offline(True)
    game.run("document.dispatchEvent(new Event('visibilitychange'))")
    game.run("window.dispatchEvent(new Event('blur')); window.dispatchEvent(new Event('focus'))")
    game.page.wait_for_timeout(500)
    expect(game.canvas).to_be_focused()
    expect(game.landing).to_be_hidden()
    assert game.site.revisions_read == 3
    assert game.count("client stop") == game.count("engine stop") == 0


def both_sides_talk_before_the_engine_is_ready(game):
    game.start()
    game.run("wyramTest.client.onPacket(Uint8Array.of(1))")
    game.run("wyramTest.engine.onPacket(Uint8Array.of(2))")
    log = game.log()
    assert log[-2:] == ["engine send 1", "client receive 2"], log
    assert log.index("engine open") < log.index("client start"), log


def a_deployment_during_startup_asks_for_a_reload(game):
    game.start()
    game.run("wyramTest.engine.ready()")
    game.site.revision = SECOND
    game.run("wyramTest.client.onReady()")
    game.expect_stopped("Wyram was updated. Reload to play the new version.", link="Reload")
    game.retry.click()
    expect(game.play).to_be_visible()
    game.start()
    game.run("wyramTest.engine.ready(); wyramTest.client.onReady()")
    expect(game.canvas).to_be_focused()


def a_deployment_before_the_click_asks_for_a_reload(game):
    game.site.revision = SECOND
    game.play.click()
    expect(game.status).to_have_text("Wyram was updated. Reload to play the new version.")
    expect(game.retry).to_have_text("Reload")
    expect(game.retry).to_be_focused()
    assert game.log() == [], game.log()


def losing_the_network_before_the_last_check_ends_startup(game):
    game.start()
    game.run("wyramTest.engine.ready()")
    game.context.set_offline(True)
    game.run("wyramTest.client.onReady()")
    game.expect_stopped("Wyram couldn’t load. Check your connection and try again.")


def an_engine_failure_during_startup_stops_the_client(game):
    game.start()
    game.run("wyramTest.engine.fail('The Wyram world stopped.')")
    game.expect_stopped("Wyram couldn’t load. Check your connection and try again.")
    # The client can finish its first frame after the page gave up.
    game.run("wyramTest.client.onReady()")
    game.page.wait_for_timeout(300)
    game.expect_stopped("Wyram couldn’t load. Check your connection and try again.")
    assert game.site.revisions_read == 2


def a_startup_that_takes_too_long_stops_both_sides(game):
    game.start()
    game.page.clock.fast_forward(240_000)
    game.expect_stopped(SLOW)


def a_hidden_page_gets_its_whole_startup_time_once_it_shows(game):
    game.start()
    game.page.clock.fast_forward(100_000)
    # A hidden page draws no frame, so the first one cannot come.
    game.show(False)
    game.page.clock.fast_forward(3_600_000)
    game.expect_starting()
    game.show(True)
    game.page.clock.fast_forward(100_000)
    game.expect_starting()
    # Shown again and still stalled, it ends after the time it had left.
    game.page.clock.fast_forward(40_000)
    game.expect_stopped(SLOW)


def a_page_hidden_from_the_click_on_starts_once_it_shows(game):
    game.show(False)
    game.start()
    game.page.clock.fast_forward(3_600_000)
    game.show(True)
    game.run("wyramTest.engine.ready(); wyramTest.client.onReady()")
    expect(game.canvas).to_be_focused()
    game.page.clock.fast_forward(3_600_000)
    game.show(False)
    game.show(True)
    game.page.clock.fast_forward(3_600_000)
    expect(game.landing).to_be_hidden()
    assert (game.count("engine stop"), game.count("client stop")) == (0, 0), game.log()


def a_failure_while_hidden_still_ends_the_session(game):
    game.start()
    game.show(False)
    game.run("wyramTest.engine.fail('The Wyram world stopped.')")
    game.show(True)
    game.page.clock.fast_forward(3_600_000)
    game.expect_stopped("Wyram couldn’t load. Check your connection and try again.")


def a_timeout_while_the_client_loads_never_starts_it(game):
    game.play.click()
    game.wait_for("client init")
    game.page.clock.fast_forward(240_000)
    expect(game.status).to_have_text(SLOW)
    game.run("wyramTest.finishInit()")
    game.page.wait_for_timeout(300)
    assert game.log() == ["client init"], game.log()
    expect(game.canvas).to_be_hidden()
    expect(game.retry).to_be_focused()


def a_failure_in_play_stops_both_sides(game):
    game.start()
    game.run("wyramTest.engine.ready(); wyramTest.client.onReady()")
    expect(game.canvas).to_be_focused()
    game.run("wyramTest.engine.fail('The Wyram world stopped.')")
    game.expect_stopped("The game stopped. Try again to start a new world.")
    # The client reports the terminated engine too. Nothing runs twice.
    game.run("wyramTest.client.onError('Could not deliver game input to the engine.')")
    game.expect_stopped("The game stopped. Try again to start a new world.")


def a_client_failure_stops_the_engine(game):
    game.start()
    game.run("wyramTest.client.onError('WebGPU initialization failed. No adapter.')")
    game.expect_stopped("Wyram couldn’t start WebGPU. Check graphics acceleration or try another desktop browser.")


def a_catalog_the_client_cannot_read_is_named_without_its_details(game):
    game.start()
    game.run(
        "wyramTest.client.onError('The browser client could not read the shapes of connecting blocks."
        " shape 7 names side 9')"
    )
    game.expect_stopped(CATALOG)
    assert "shape 7" not in game.page.locator("body").inner_text()


def a_catalog_the_game_refuses_is_named_too(game):
    game.start()
    game.run(
        "wyramTest.client.onError('The session ended: the engine sent shapes of connecting blocks"
        " that this client cannot read: shape 7 names side 9.')"
    )
    game.expect_stopped(CATALOG)


def a_browser_that_falls_behind_while_starting_is_told_so(game):
    game.start()
    game.run("wyramTest.client.onError('The browser could not keep up with the world stream.')")
    game.expect_stopped(BEHIND)


def an_engine_that_stops_reading_edits_in_play_is_named(game):
    game.start()
    game.run("wyramTest.engine.ready(); wyramTest.client.onReady()")
    expect(game.canvas).to_be_focused()
    game.run("wyramTest.engine.fail('Wyram is no longer reading edits')")
    game.expect_stopped(BEHIND)


def leaving_the_page_stops_both_sides(game):
    game.start()
    game.run("wyramTest.engine.ready(); wyramTest.client.onReady()")
    expect(game.canvas).to_be_focused()
    game.run("window.dispatchEvent(new PageTransitionEvent('pagehide'))")
    assert (game.count("engine stop"), game.count("client stop")) == (1, 1), game.log()


CHECKS = [
    (the_icon_is_the_square_that_windows_embeds, {}),
    (a_browser_without_webgpu_is_told_what_the_game_needs, {"gpu": False, "playable": False}),
    (a_site_without_its_revision_offers_no_game, {"missing": ["REVISION"], "playable": False}),
    (a_game_file_that_fails_to_load_ends_startup, {"missing": ["client/client.js"]}),
    (a_ready_game_takes_focus_and_needs_no_network, {}),
    (both_sides_talk_before_the_engine_is_ready, {}),
    (a_deployment_during_startup_asks_for_a_reload, {}),
    (a_deployment_before_the_click_asks_for_a_reload, {}),
    (losing_the_network_before_the_last_check_ends_startup, {}),
    (an_engine_failure_during_startup_stops_the_client, {}),
    (a_startup_that_takes_too_long_stops_both_sides, {"clock": True}),
    (a_hidden_page_gets_its_whole_startup_time_once_it_shows, {"clock": True}),
    (a_page_hidden_from_the_click_on_starts_once_it_shows, {"clock": True}),
    (a_failure_while_hidden_still_ends_the_session, {"clock": True}),
    (a_timeout_while_the_client_loads_never_starts_it, {"clock": True, "hold_init": True}),
    (a_failure_in_play_stops_both_sides, {}),
    (a_client_failure_stops_the_engine, {}),
    (a_catalog_the_client_cannot_read_is_named_without_its_details, {}),
    (a_catalog_the_game_refuses_is_named_too, {}),
    (a_browser_that_falls_behind_while_starting_is_told_so, {}),
    (an_engine_that_stops_reading_edits_in_play_is_named, {}),
    (leaving_the_page_stops_both_sides, {}),
]


def main():
    failed = 0
    with Site(("127.0.0.1", 0), Handler) as site, sync_playwright() as playwright:
        threading.Thread(target=site.serve_forever, daemon=True).start()
        browser = playwright.chromium.launch(channel=os.environ.get("WYRAM_BROWSER_CHANNEL"))
        for check, options in CHECKS:
            site.revisions_read = 0
            try:
                game = Game(browser, site, **options)
                check(game)
                game.close()
                print("ok  ", check.__name__)
            except Exception:
                failed += 1
                print("FAIL", check.__name__)
                traceback.print_exc()
        browser.close()
        site.shutdown()
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
