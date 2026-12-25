"""Play the Wyram browser bundle as a visitor does and report what happened.

    python web/acceptance/run.py web/dist
    python web/acceptance/run.py https://www.harrisonn.dev/wyram/

Every check uses the page, the keyboard, the mouse and the picture on screen.
"""

import argparse
import json
import re
import sys
import time
from datetime import datetime
from pathlib import Path
from urllib.parse import urljoin

from playwright.sync_api import Error, sync_playwright

sys.path.insert(0, str(Path(__file__).parent))
import sight  # noqa: E402
from host import Host  # noqa: E402

VIEWPORT = {"width": 1280, "height": 720}
MIDDLE = (VIEWPORT["width"] / 2, VIEWPORT["height"] / 2)
# A canvas nobody drew on is one colour. The hotbar and the position readout
# over an empty world leave almost all of it that way.
EMPTY = 0.9
# Shares of the picture. On the official world a second of walking or a turn
# changes over a third of it and standing still under 3%. An edit changes at
# least a quarter of the picture around the crosshair.
MOVED = 0.1
STILL = 0.05
EDITED = 0.1
# Shares of the picture with the colour of the blue crystal. One placed at the
# crosshair fills most of the middle. From eleven blocks up it is 15 cells.
MARKED = 0.15
CLEAR = 0.02
FOUND = 4 / (sight.COLUMNS * sight.ROWS)
# Over open sea a flight changes 3% of the picture between looks, and hovering 0.5%.
FROZEN = 0.01
# The mouse turns the dwarf 0.002 radians a pixel.
DOWN = 436  # 50 degrees: the ground two steps ahead
ASIDE = 300
# Another block, clear of the first and of the dwarf, who cannot build into itself.
OTHER = {"right": 400, "down": -150}
TILT = 175  # the ground streams past a view tilted 20 degrees
PLUMB = 775  # the view stops 1.55 radians below level

ADAPTER = """async () => {
  if (!navigator.gpu) return "no WebGPU";
  const adapter = await navigator.gpu.requestAdapter();
  if (!adapter) return "WebGPU without a graphics adapter";
  const { vendor, architecture, device, description } = adapter.info;
  const names = [vendor, architecture, device, description].filter(Boolean).join(" ");
  return names + (adapter.info.isFallbackAdapter ? " (software fallback)" : "");
}"""

# Everything a page can leave behind for a later visit, as names and sizes.
STORED = """async () => {
  const kept = {};
  for (const [kind, store] of [["localStorage", localStorage], ["sessionStorage", sessionStorage]])
    for (let i = 0; i < store.length; i++)
      kept[kind + " " + store.key(i)] = store.getItem(store.key(i)).length;
  for (const database of await indexedDB.databases())
    kept["IndexedDB " + database.name] = database.version;
  for await (const [name, entry] of (await navigator.storage.getDirectory()).entries())
    kept["private file " + name] = entry.kind === "file" ? (await entry.getFile()).size : "folder";
  for (const name of await caches.keys())
    for (const request of await (await caches.open(name)).keys())
      kept["cache " + request.url] = name;
  return kept;
}"""

MANUAL = [
    "Open the game from the blog link, and load the game after a new version is deployed "
    "(with a landing page left open across the deployment). Roll back once.",
    "Press the real Escape key and switch windows and tabs in a visible browser. This run "
    "sends Escape to the page and loses the mouse to another tab, but an automated tab "
    "never reports itself hidden.",
    "Read XYZ on the kept offline and absence screenshots and confirm each trip left the "
    "terrain that was loaded before it. No picture can show that the region with the "
    "marker was unloaded meanwhile. Only a build whose page store drops writes proves it.",
    "Walk the bridge, hole and water channel of web/session/acceptance.md across a region "
    "boundary. This run leaves one block behind and never changes it after the return.",
    "Visit the four realms, remains, a sealed cavern and the hook courses of #143 and #90, "
    "and compare terrain, movement and liquids with the Windows package of the same revision.",
    "Record frame times, simulation delays and peak memory over repeated travel.",
    "Repeat in every browser and on every GPU the release claims. This run covers one.",
    "Run the packaged Windows checks against the baseline. They are outside this harness.",
]


class Failed(Exception):
    """The game did not do what a visitor is promised."""


class NotRun(Exception):
    """This browser could not put the game in the situation the check needs."""


class Tab:
    """One tab on the game, seen and driven as a visitor would."""

    def __init__(self, run, context, name):
        self.run = run
        self.name = name
        self.page = context.new_page()
        self.complaints = []
        run.tabs.append(self)
        self.page.on("pageerror", lambda error: self.complaints.append(str(error)))
        self.page.on(
            "console",
            lambda message: message.type == "error" and self.complaints.append(message.text),
        )
        self.play = self.page.get_by_role("button", name="Play Wyram")
        self.status = self.page.get_by_role("status")
        self.retry = self.page.get_by_role("link", name=re.compile("try again|reload", re.I))
        self.windows = self.page.get_by_role("link", name=re.compile("Windows"))
        self.landing = self.page.get_by_role("main")
        self.game = self.page.get_by_role("application", name="Wyram")

    def shows(self, locator):
        # The landing page reloads itself once to come under its own worker.
        try:
            return locator.is_visible()
        except Error:
            return False

    def says(self):
        try:
            return self.status.inner_text(timeout=1000).strip() or "nothing"
        except Error:
            return "nothing"

    def playing(self):
        return self.shows(self.game) and not self.shows(self.landing)

    # Seeing

    def see(self, label=None):
        png = self.page.screenshot()
        if label:
            self.run.keep(f"{self.name}-{label}", png)
        return sight.reduce(self.run.darkroom, png)

    def rest(self, label):
        """The view once it holds still."""
        frame, _ = sight.settle(self.see)
        self.run.keep(f"{self.name}-{label}", frame.png)
        return frame

    def motion(self, seconds=1.0):
        """How much of the view changes over this long."""
        before = self.see()
        time.sleep(seconds)
        return sight.changed(before, self.see())

    # Arriving

    def open(self):
        """Open the game URL. Returns the seconds until the offer to play."""
        start = time.monotonic()
        self.page.goto(self.run.url)
        self.await_offer()
        return time.monotonic() - start

    def await_offer(self):
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            if self.shows(self.play):
                return
            if self.shows(self.retry):
                raise Failed(f"The page offers no game. It says: {self.says()}")
            time.sleep(0.1)
        raise Failed(f"No Play button after 60 s. The page says: {self.says()}")

    def start_world(self):
        """Press Play and wait for a world on screen. Returns the seconds it took."""
        start = time.monotonic()
        self.play.click()
        deadline = start + self.run.patience
        while not self.playing():
            if self.shows(self.retry):
                raise Failed(f"The game did not start. The page says: {self.says()}")
            if time.monotonic() > deadline:
                raise Failed(
                    f"Still not playing {self.run.patience} s after Play. "
                    f"The page says: {self.says()}"
                )
            time.sleep(0.1)
        if not self.game.evaluate("canvas => document.activeElement === canvas"):
            raise Failed("The game appeared without keyboard focus.")
        frame = self.see()
        deadline = time.monotonic() + 30
        while sight.flat(frame) > EMPTY and time.monotonic() < deadline:
            time.sleep(0.5)
            frame = self.see()
        self.run.keep(f"{self.name}-arrived", frame.png)
        if sight.flat(frame) > EMPTY:
            raise Failed(
                f"The page says the game is ready, but {sight.flat(frame):.0%} of the "
                "canvas is one flat colour. Nothing was drawn."
            )
        return time.monotonic() - start

    def arrive(self):
        """Open the game, start a world and take the mouse."""
        self.open()
        self.start_world()
        self.capture()

    # Playing

    def captured(self, within=0.0):
        deadline = time.monotonic() + within
        while True:
            if self.game.evaluate("canvas => document.pointerLockElement === canvas"):
                return True
            if time.monotonic() >= deadline:
                return False
            time.sleep(0.1)

    def capture(self):
        """Click the game, as its "Click to play" asks, and wait for the prompt to go."""
        asking = self.see()
        self.page.mouse.click(*MIDDLE)
        self.run.pointer = MIDDLE
        if not self.captured(within=5):
            raise Failed("Clicking the game did not capture the mouse.")
        # The browser grants the mouse a moment before the game takes it.
        deadline = time.monotonic() + 3
        while sight.changed(asking, self.see(), sight.PROMPT) <= 0.05:
            if time.monotonic() > deadline:
                raise Failed('The game has the mouse and still shows "Click to play".')
        self.settle_mouse()

    def settle_mouse(self):
        # The first movement of a newly captured mouse only tells the browser
        # where it is. Spend it on a pixel.
        self.turn(right=1)

    def resume(self):
        """Leave the menu that opens when the mouse gets away."""
        self.page.bring_to_front()
        if self.captured():
            return
        self.page.keyboard.press("Escape")
        if self.captured(within=2):
            time.sleep(0.5)
            self.settle_mouse()
        else:
            self.capture()

    def turn(self, right=0, down=0):
        # A captured mouse reports how far it travelled, so the pointer may
        # leave the window. The browser measures from where the pointer last
        # was in any tab.
        self.run.pointer = (self.run.pointer[0] + right, self.run.pointer[1] + down)
        self.page.mouse.move(*self.run.pointer)

    def click(self, button="left"):
        self.page.mouse.down(button=button)
        self.page.mouse.up(button=button)

    def look_at_ground(self, label):
        self.turn(down=DOWN)
        return self.rest(label)

    def look_below(self, label):
        """The view straight down, then level again."""
        self.turn(down=PLUMB + 100)
        frame = self.rest(label)
        self.turn(down=-PLUMB)
        return frame

    def take_off(self):
        self.page.keyboard.press("v")
        self.page.keyboard.down("Space")
        time.sleep(1)
        self.page.keyboard.up("Space")

    def fly(self, seconds):
        """Fly ahead for this long, at 12 blocks a second.

        Returns the longest time the view stood still on the way. Looks are
        over a second apart, so shorter stalls go unseen.
        """
        self.turn(down=TILT)
        self.page.keyboard.down("w")
        start = moved = time.monotonic()
        still = 0.0
        before = self.see()
        # Stop looking early: both legs of a return trip must last the same.
        while time.monotonic() - start < seconds - 4:
            frame = self.see()
            if sight.changed(before, frame) > FROZEN:
                moved = time.monotonic()
            still = max(still, time.monotonic() - moved)
            before = frame
        time.sleep(max(0.0, start + seconds - time.monotonic()))
        self.page.keyboard.up("w")
        self.turn(down=-TILT)
        if not self.playing():
            raise Failed(f"The game stopped in flight. The page says: {self.says()}")
        if still >= 5:
            raise Failed(f"In flight the view stood still for {still:.0f} s with W held.")
        return round(still, 1)

    def dig(self, before, label):
        """Left click on the block under the crosshair. Returns the view with the hole."""
        self.click()
        after = self.rest(label)
        if sight.changed(before, after, sight.CENTER) < EDITED:
            raise Failed("A left click on the ground left it looking the same. No block was dug.")
        return after

    def build(self, before, label):
        """Right click with the first hotbar block. Returns the view with the block."""
        self.click("right")
        after = self.rest(label)
        if sight.changed(before, after, sight.CENTER) < EDITED:
            raise Failed("A right click on the ground left it looking the same. No block was placed.")
        return after


def untouched(tab):
    """Whether a tab at its starting place shows no marker at either spot the tabs build on."""
    here = sight.crystal(tab.look_at_ground("first-spot"), sight.CENTER)
    tab.turn(**OTHER)
    return max(here, sight.crystal(tab.rest("second-spot"), sight.CENTER)) <= CLEAR


class Run:
    def __init__(self, playwright, arguments):
        self.playwright = playwright
        self.arguments = arguments
        self.host = None
        if re.match(r"https?://", arguments.target):
            self.url = arguments.target.rstrip("/") + "/"
            self.outside = urljoin(self.url, "/")
        else:
            if not (Path(arguments.target) / "index.html").is_file():
                raise SystemExit(f"{arguments.target} holds no index.html. Build the bundle first.")
            self.host = Host(arguments.target)
            self.url, self.outside = self.host.url, self.host.outside
        self.patience = arguments.startup
        self.evidence = Path(arguments.evidence)
        self.evidence.mkdir(parents=True, exist_ok=True)
        self.kept = 0
        self.scenario = ""
        self.contexts = []
        self.tabs = []
        self.pointer = MIDDLE
        self.browsers = []  # opened by a scenario, with other switches
        self.asked = []  # (method, URL) of every request the browser reports
        self.report = {"target": arguments.target, "checks": [], "measurements": {}}
        self.browser = self.launch()  # closed last, with the run
        self.report["browser"] = f"{arguments.browser} {self.browser.version}"
        self.darkroom = self.browser.new_context().new_page()
        bench = self.browser.new_page()
        bench.goto(self.outside)
        self.report["graphics"] = bench.evaluate(ADAPTER)
        bench.close()

    def launch(self, *switches):
        browser = self.playwright.chromium.launch(
            channel=None if self.arguments.browser == "chromium" else self.arguments.browser,
            headless=not self.arguments.headed,
            args=[*self.arguments.browser_arg, *switches],
        )
        self.browsers.append(browser)
        return browser

    def profile(self, browser=None):
        """A clean browser profile, as on a first visit."""
        context = (browser or self.browser).new_context(viewport=VIEWPORT)
        context.set_default_timeout(15_000)
        context.on("request", lambda request: self.asked.append((request.method, request.url)))
        self.contexts.append(context)
        return context

    def traffic(self):
        """Every request so far. The local host sees the service worker's too."""
        if self.host:
            return [(method, urljoin(self.outside, path)) for method, path in self.host.requests]
        return list(self.asked)

    def cut_network(self, context):
        if self.host:
            self.host.cut()
        else:
            context.set_offline(True)

    def keep(self, label, png):
        self.kept += 1
        (self.evidence / f"{self.kept:02}-{self.scenario}-{label}.png").write_bytes(png)

    def measure(self, name, value):
        self.report["measurements"][name] = value
        print(f"       {name}: {value}")

    def check(self, name, scenario):
        self.scenario = name
        print(f"  ...  {name}: {scenario.__doc__}", flush=True)
        entry = {"name": name, "promise": scenario.__doc__, "result": "passed"}
        try:
            scenario(self)
        except NotRun as reason:
            entry.update(result="not run", problem=str(reason))
        except (Failed, Error) as problem:
            entry.update(result="failed", problem=str(problem))
            for tab in self.tabs:
                try:
                    self.keep(f"{tab.name}-failed", tab.page.screenshot())
                except Error:
                    pass
        # A lost graphics device or a stopped engine is reported here, even
        # by a scenario that expects it.
        complaints = [line for tab in self.tabs for line in tab.complaints]
        if complaints:
            entry["console"] = complaints[-10:]
        for opened in [*self.contexts, *self.browsers[1:]]:
            try:
                opened.close()
            except Error:
                pass
        self.contexts, self.tabs, self.browsers = [], [], self.browsers[:1]
        if self.host:
            self.host.offline = False
        self.report["checks"].append(entry)
        print(f"  {entry['result'].upper():8} {name}")
        if "problem" in entry:
            print(f"       {entry['problem']}")
        for line in entry.get("console", []):
            print(f"       console: {line[:300]}")

    def close(self):
        for browser in self.browsers:
            browser.close()
        if self.host:
            self.host.close()


def landing(run):
    """A first visit and a reload reach an isolated page that explains the temporary world."""
    context = run.profile()
    tab = Tab(run, context, "visitor")
    run.measure("seconds until Play is offered on a first visit", round(tab.open(), 1))
    tab.see("first-visit")
    if not tab.page.evaluate("crossOriginIsolated"):
        raise Failed("The first visit offers Play on a page without shared memory.")
    words = tab.landing.inner_text()
    if not (re.search("temporary", words, re.I) and re.search("reload|clos", words, re.I)):
        raise Failed("The page does not say before play that the world ends with the tab.")
    if not tab.shows(tab.windows):
        raise Failed("The page shows no way to the Windows game.")
    extras = tab.page.locator("button:visible, input:visible, select:visible, textarea:visible")
    if extras.count() != 1:
        raise Failed(f"Play should be the only control. Found: {extras.all_inner_texts()}")
    offers = " ".join(tab.page.get_by_role("link").all_inner_texts())
    if re.search(r"restore|import|resume|continue|\bload\b", offers, re.I):
        raise Failed(f"The page offers to bring a world or plugin back: {offers}")

    start = time.monotonic()
    tab.page.reload()
    tab.await_offer()
    run.measure("seconds until Play is offered after a reload", round(time.monotonic() - start, 1))
    if not tab.page.evaluate("crossOriginIsolated"):
        raise Failed("The page lost shared memory on reload.")
    revision = tab.page.evaluate("fetch('./REVISION').then(r => r.ok ? r.text() : '')").strip()
    run.measure("revision the page serves", revision or "none")
    wanted = run.arguments.revision
    if wanted and revision != wanted:
        raise Failed(f"Expected revision {wanted}, and the page serves {revision or 'none'}.")

    scopes = tab.page.evaluate(
        "navigator.serviceWorker.getRegistrations().then(all => all.map(one => one.scope))"
    )
    run.measure("worker scopes", scopes)
    if any(not scope.startswith(run.url) for scope in scopes):
        raise Failed(f"A worker of the game reaches beyond the game: {scopes}")
    if run.outside != run.url:
        article = context.new_page()
        fetched = []
        article.on("request", lambda request: fetched.append(request.url))
        article.goto(run.outside, wait_until="load")
        if article.evaluate("!!navigator.serviceWorker.controller"):
            raise Failed(f"{run.outside} is under the game's worker after a visit to the game.")
        loaded = [url for url in fetched if url.startswith(run.url)]
        if loaded:
            raise Failed(f"{run.outside} downloaded game files: {loaded}")


def unsupported(run):
    """A browser without usable graphics gets an explanation and a way onward, not a stuck loader."""
    tab = Tab(run, run.profile(run.launch("--disable-gpu")), "no-graphics")
    try:
        tab.open()
        tab.play.click()
        deadline = time.monotonic() + 90
        while not tab.shows(tab.retry):
            if tab.playing():
                raise NotRun("This browser draws the game even with its GPU switched off.")
            if time.monotonic() > deadline:
                raise Failed(f"No way onward 90 s after Play. The page says: {tab.says()}")
            time.sleep(0.1)
    except Failed:
        # Explaining before Play is as good. Anything else fails below.
        if not tab.shows(tab.retry):
            raise
    told = tab.says()
    tab.see("explained")
    run.measure("what a browser without graphics is told", told)
    if tab.shows(tab.game) or tab.shows(tab.play):
        raise Failed("The page still shows a game it cannot run.")
    if not re.search("WebGPU|graphics", told, re.I):
        raise Failed(f"The page does not say what is missing. It says: {told}")
    if not tab.shows(tab.windows):
        raise Failed("The page shows no way to the Windows game.")


def lighting(run):
    """A one-pixel resize must not shade the ground on a diagonal."""
    tab = Tab(run, run.profile(), "lighting")
    tab.arrive()

    def brightness(frame, region):
        cells = frame.within(region)
        return round(sum(sum(rgb) for rgb in cells) / (3 * len(cells)), 1)

    # The default world opens in daylight facing open sky above the sea.
    sky = brightness(tab.rest("daylight"), (0.30, 0.04, 0.70, 0.19))
    run.measure("daylight sky brightness (0–255)", sky)
    tab.take_off()
    tab.turn(down=350)
    ground = (0.56, 0.56, 0.94, 0.94)
    even = brightness(tab.rest("even"), ground)
    tab.page.set_viewport_size({"width": 1281, "height": 721})
    odd = brightness(tab.rest("odd"), ground)
    run.measure("lower right brightness at even and odd sizes", [even, odd])
    if abs(even - odd) > 8:
        raise Failed(f"One pixel changed the brightness of the ground from {even} to {odd}.")
    if sky < 170:
        raise Failed(f"The morning sky is too dark ({sky}). Check the canvas colour space.")


def play(run):
    """A visitor arrives in a world, walks, looks around, digs a block and places one."""
    served = run.host.sent if run.host else 0
    tab = Tab(run, run.profile(), "visitor")
    tab.open()
    run.measure("seconds from Play to a world on screen", round(tab.start_world(), 1))
    if run.host:
        megabytes = round((run.host.sent - served) / 1e6, 1)
        run.measure("megabytes served to a first visit, uncompressed", megabytes)
    tab.capture()

    standing = tab.rest("standing")
    tab.page.keyboard.down("w")
    time.sleep(1.5)
    walking = tab.see("walking")
    tab.page.keyboard.up("w")
    if sight.changed(standing, walking) < MOVED:
        raise Failed("Holding W for 1.5 s left the view as it was. The dwarf did not walk.")
    time.sleep(1)
    if tab.motion() > STILL:
        raise Failed("The view kept moving after W was released.")

    stopped = tab.see()
    tab.turn(right=ASIDE)
    time.sleep(0.5)
    if sight.changed(stopped, tab.see("turned")) < MOVED:
        raise Failed("Moving the mouse did not turn the view.")

    ground = tab.look_at_ground("ground")
    hole = tab.dig(ground, "dug")
    tab.build(hole, "built")

    tab.page.set_viewport_size({"width": 1000, "height": 600})
    time.sleep(1)
    box = tab.game.bounding_box()
    resized = tab.see("resized")
    tab.page.set_viewport_size(VIEWPORT)
    if (box["width"], box["height"]) != (1000, 600) or sight.flat(resized) > EMPTY:
        raise Failed(f"The game did not follow the window to 1000 by 600. It covers {box}.")


def focus(run):
    """Letting go of the mouse or changing tabs stops the dwarf, and play resumes on request."""
    context = run.profile()
    tab = Tab(run, context, "visitor")
    tab.arrive()

    def walk():
        tab.page.keyboard.down("w")
        time.sleep(0.7)
        if tab.motion(0.5) < MOVED:
            raise Failed("Holding W did not move the view.")

    # W stays down throughout, as it does under a finger.
    walk()
    tab.page.keyboard.press("Escape")
    if tab.captured(within=2):
        raise Failed("Escape did not release the mouse.")
    time.sleep(1)
    tab.see("mouse-released")
    if tab.motion() > STILL:
        raise Failed("The dwarf kept walking after Escape released the mouse.")
    tab.resume()
    if not tab.captured():
        raise Failed("Play could not be resumed after Escape.")
    tab.page.keyboard.down("w")  # the keyboard repeats a key that is still down
    time.sleep(1)
    if tab.motion() > STILL:
        raise Failed("The dwarf walked off on resume, from a key press made before the pause.")
    tab.page.keyboard.up("w")

    walk()
    article = context.new_page()
    article.goto(run.outside)
    article.bring_to_front()
    time.sleep(1)
    noticed = not tab.captured() or tab.page.evaluate("document.hidden")
    moving = tab.motion()
    tab.see("behind-another-tab")
    article.close()
    if not noticed:
        tab.page.keyboard.up("w")
        raise NotRun("This browser left the game in control of the mouse behind another tab.")
    if moving > STILL:
        raise Failed("The dwarf kept walking while another tab was in front.")
    tab.resume()
    time.sleep(1)
    if tab.motion() > STILL:
        raise Failed("The dwarf walked off when the visitor came back to the tab.")
    tab.page.keyboard.up("w")
    walk()
    tab.page.keyboard.up("w")


def offline(run):
    """With the network gone the world still takes an edit and a flight to somewhere else."""
    context = run.profile()
    tab = Tab(run, context, "visitor")
    tab.arrive()
    start = tab.rest("before-the-cut")
    run.cut_network(context)

    tab.dig(tab.look_at_ground("ground"), "dug")
    tab.turn(down=-DOWN)
    tab.take_off()
    run.measure("longest still view in offline flight, seconds", tab.fly(run.arguments.travel))
    there = tab.rest("after-the-trip")
    if sight.flat(there) > EMPTY:
        raise Failed("After the trip nothing is drawn.")
    if sight.changed(start, there) < MOVED:
        raise Failed(f"{run.arguments.travel} s of flying straight ahead left the same view.")
    tab.turn(right=ASIDE)
    time.sleep(0.5)
    if sight.changed(there, tab.see("turned-there")) < MOVED:
        raise Failed("After the trip the view no longer follows the mouse.")
    tab.look_below("below-there")
    if run.host:
        run.measure("requests refused after the cut", run.host.refused)


def absence(run):
    """A block left behind is still there after a trip beyond the horizon and over a minute away."""
    tab = Tab(run, run.profile(), "visitor")
    tab.arrive()
    tab.build(tab.look_at_ground("ground"), "marker")
    for aside in (110, -220, 110):  # more blocks beside it, to show from the air
        tab.turn(right=aside)
        tab.click("right")
        time.sleep(0.4)
    tab.turn(down=-DOWN)
    tab.take_off()
    if sight.crystal(tab.look_below("marker-from-above")) < FOUND:
        raise Failed("The block placed a moment ago cannot be seen from above.")

    travel, away = run.arguments.travel, run.arguments.away
    run.measure("longest still view in flight, seconds", tab.fly(travel))
    tab.see("far-away")
    time.sleep(away)
    tab.turn(right=PLUMB * 2 + 21, down=TILT)  # half a turn, with the ground ahead in view
    time.sleep(0.5)
    if sight.crystal(tab.see("facing-back"), sight.GROUND) >= FOUND:
        raise NotRun(f"{travel} s of flight did not take the dwarf out of sight of the block.")
    # A loaded world runs behind the clock, and by a different amount each
    # way. Fly back a few blocks at a time until the block is in sight.
    for hops in range(1, 151):
        tab.page.keyboard.down("w")
        time.sleep(0.5)
        tab.page.keyboard.up("w")
        back = tab.see()
        if sight.crystal(back, sight.GROUND) >= FOUND or not tab.playing():
            break
    run.keep("visitor-block-in-sight", back.png)
    if not tab.playing():
        raise Failed(f"The game stopped on the way back. The page says: {tab.says()}")
    if sight.crystal(back, sight.GROUND) < FOUND:
        raise Failed(
            f"After {travel} s of flight and {away} s away, {hops} short flights back "
            "never brought the block into sight."
        )
    run.measure("short flights back until the block was in sight", hops)


def sessions(run):
    """Two tabs keep separate worlds, a reload starts over, and nothing is stored or sent."""
    before = len(run.traffic())
    profile = run.profile()
    first = Tab(run, profile, "first")
    first.open()
    stored = first.page.evaluate(STORED)
    first.start_world()
    first.capture()
    marker = first.build(first.look_at_ground("ground"), "marker")
    if sight.crystal(marker, sight.CENTER) < MARKED:
        raise Failed("The first hotbar block is not the blue crystal this check looks for.")

    second = Tab(run, profile, "second")
    second.arrive()
    if not untouched(second):
        raise Failed("A second tab opened on the block placed in the first tab.")
    second.build(second.see(), "own-marker")

    first.resume()
    if sight.crystal(first.rest("after-second-tab"), sight.CENTER) < MARKED:
        raise Failed("The first tab lost its block while a second tab played.")
    first.turn(**OTHER)
    if sight.crystal(first.rest("second-spot"), sight.CENTER) > CLEAR:
        raise Failed("The block placed in the second tab appeared in the first.")

    left = first.page.evaluate(STORED)
    wrote = {name: size for name, size in left.items() if stored.get(name) != size}
    run.measure("left in site storage by play", wrote or "nothing")
    stray = [name for name in wrote if not name.startswith("cache " + run.url)]
    if stray:
        raise Failed(f"Play left data the next visit could read: {stray}")
    sent = [(method, url) for method, url in run.traffic()[before:]
            if method not in ("GET", "HEAD") or not url.startswith((run.url, "blob:", "data:"))]
    if sent:
        raise Failed(f"The game sent or fetched beyond its own files: {sent[:10]}")

    first.page.reload()
    first.await_offer()
    first.start_world()
    first.capture()
    if not untouched(first):
        raise Failed("A reload brought back a block of the world before it.")

    second.resume()
    if sight.crystal(second.rest("after-first-reloaded"), sight.CENTER) < MARKED:
        raise Failed("Reloading the first tab took the second tab's block away.")
    second.page.close()
    third = Tab(run, profile, "reopened")
    third.arrive()
    if not untouched(third):
        raise Failed("A tab opened after the second was closed shows a block of an earlier world.")


SCENARIOS = {
    "landing": landing,
    "unsupported": unsupported,
    "lighting": lighting,
    "play": play,
    "focus": focus,
    "offline": offline,
    "absence": absence,
    "sessions": sessions,
}


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("target", help="a built bundle directory or the URL of a deployed game")
    parser.add_argument("--only", action="append", choices=SCENARIOS, help="run these scenarios")
    parser.add_argument("--revision", help="the commit the page must serve")
    parser.add_argument("--browser", default="chrome", help="chrome, msedge or chromium")
    parser.add_argument("--headed", action="store_true", help="show the browser window")
    parser.add_argument("--browser-arg", action="append", default=[], help="a browser switch")
    parser.add_argument("--startup", type=int, default=300, help="seconds to wait for a world")
    parser.add_argument("--travel", type=int, default=20, help="seconds of flight each way")
    parser.add_argument("--away", type=int, default=70, help="seconds to stay away from a block")
    parser.add_argument(
        "--evidence",
        default=str(Path(__file__).parent / "evidence" / datetime.now().strftime("%Y%m%d-%H%M%S")),
        help="where screenshots and the report go",
    )
    arguments = parser.parse_args()
    with sync_playwright() as playwright:
        run = Run(playwright, arguments)
        print(f"Playing {run.url} in {run.report['browser']} on {run.report['graphics']}")
        try:
            for name in arguments.only or SCENARIOS:
                run.check(name, SCENARIOS[name])
        finally:
            run.close()
    results = {check["name"]: check["result"] for check in run.report["checks"]}
    skipped = [name for name in SCENARIOS if name not in results]
    run.report["not selected"] = skipped
    run.report["left to a person"] = MANUAL
    (run.evidence / "report.json").write_text(json.dumps(run.report, indent=2))
    print(f"\nEvidence in {run.evidence}")
    print("Left to a person:")
    for item in MANUAL:
        print(f"  - {item}")
    failed = [name for name, result in results.items() if result == "failed"]
    unrun = [name for name, result in results.items() if result == "not run"] + skipped
    if failed:
        print(f"FAILED: {', '.join(failed)}")
    if unrun:
        print(f"NOT RUN: {', '.join(unrun)}")
    if not failed and not unrun:
        print("Every automated check passed.")
    return 1 if failed else 2 if unrun else 0


if __name__ == "__main__":
    sys.exit(main())
