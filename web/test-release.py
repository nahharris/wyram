"""Open the same archive and URL prefix the blog will serve."""

import functools
import http.server
import subprocess
import sys
import tarfile
import tempfile
import threading
from pathlib import Path

from playwright.sync_api import expect, sync_playwright

WEB = Path(__file__).parent
CHECK = WEB / "check-archive.py"
SESSION = WEB / "engine/test/session.mjs"


def check_page(page, url, revision):
    bad_assets = []

    def check_asset(response):
        if not response.url.startswith(("http:", "https:")):
            return
        if not response.url.startswith(url) or response.status >= 400:
            bad_assets.append((response.status, response.url))
        elif response.url.endswith(".wasm") and response.status == 200:
            mime = response.headers.get("content-type", "").partition(";")[0]
            if mime != "application/wasm":
                bad_assets.append((mime, response.url))

    # Include the requests made by workers, which may never reach the page.
    page.context.on("response", check_asset)
    page.on("pageerror", lambda error: print(error, file=sys.stderr))
    page.on("console", lambda msg: print(msg.text, file=sys.stderr))
    page.goto(url)
    play = page.get_by_role("button", name="Play Wyram")
    expect(play).to_be_visible(timeout=20_000)
    assert page.evaluate("crossOriginIsolated"), "First visit was not isolated"
    page.reload()
    expect(play).to_be_visible(timeout=20_000)
    assert page.evaluate("crossOriginIsolated"), "Reload lost isolation"
    page.evaluate(
        """async revision => {
            const source = await fetch("./REVISION");
            if (!source.ok || (await source.text()).trim() !== revision)
                throw Error("Wrong or missing Wyram revision");
            for (const path of ["sixpeak.txt", "Jersey10-Regular.ttf", "OFL.txt", "LICENSE"]) {
                const asset = await fetch(path);
                if (!asset.ok || !(await asset.arrayBuffer()).byteLength)
                    throw Error("Missing " + path);
            }
        }""",
        revision,
    )
    play.click()
    game = page.get_by_role("application", name="Wyram")
    retry = page.get_by_role("link", name="Try again")
    expect(game.or_(retry)).to_be_focused(timeout=250_000)
    expect(game).to_be_focused()
    assert not bad_assets, bad_assets


def check_session(page, url):
    """Play through the shipped engine worker alone: a world, an edit and a walk."""
    page.goto(url)
    page.wait_for_function("crossOriginIsolated")
    check = SESSION.read_text(encoding="utf-8").partition("export ")[2]
    print("Engine session:", page.evaluate(f"({check})()"))


def open_game(url, revision):
    with sync_playwright() as playwright:
        # Exercise WebGPU on GPU-less Ubuntu runners using SwiftShader.
        browser = playwright.chromium.launch(
            args=[
                "--enable-unsafe-webgpu",
                "--enable-features=Vulkan",
                "--use-vulkan=swiftshader",
                "--disable-vulkan-surface",
                "--use-angle=vulkan",
            ]
        )
        context = browser.new_context(viewport={"width": 960, "height": 600})
        page = context.new_page()
        check_page(page, url, revision)
        # Leaving the page ends its world, so the next engine has the machine to itself.
        page.close()
        check_session(context.new_page(), url)
        browser.close()


def check_release(revision):
    release = Path("web/release")
    archive = f"wyram-web-{revision}.tar.gz"
    subprocess.run(["sha256sum", "--check", f"{archive}.sha256"], cwd=release, check=True)
    subprocess.run([sys.executable, CHECK, release / archive, revision], check=True)

    with tempfile.TemporaryDirectory() as root:
        with tarfile.open(release / archive) as bundle:
            bundle.extractall(Path(root) / "wyram", filter="data")

        handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=root)
        with http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
            threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                open_game(f"http://127.0.0.1:{server.server_port}/wyram/", revision)
            finally:
                server.shutdown()


if __name__ == "__main__":
    check_release(sys.argv[1])
