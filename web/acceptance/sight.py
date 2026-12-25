"""Compare what the visitor sees, from screenshots of the page alone."""

import base64
import time
from dataclasses import dataclass

COLUMNS, ROWS = 128, 72

# The browser that plays the game also decodes its screenshots, in a blank page
# of another profile. This keeps the harness free of an image library.
REDUCE = """async ({ png, columns, rows }) => {
  const picture = await (await fetch("data:image/png;base64," + png)).blob();
  const canvas = new OffscreenCanvas(columns, rows);
  const context = canvas.getContext("2d", { willReadFrequently: true });
  context.imageSmoothingQuality = "high";
  context.drawImage(await createImageBitmap(picture), 0, 0, columns, rows);
  return Array.from(context.getImageData(0, 0, columns, rows).data);
}"""

WHOLE = (0.0, 0.0, 1.0, 1.0)
# Around the crosshair. A block within reach covers at least a quarter of it.
CENTER = (0.42, 0.4, 0.58, 0.6)
# Where the game writes "Click to play" until it has the mouse.
PROMPT = (0.43, 0.53, 0.57, 0.6)
# Clear of the hotbar, whose icons include the crystal.
WORLD = (0.22, 0.0, 1.0, 1.0)
# The same, below the horizon of a view tilted 20 degrees down. A clear sky can be as blue.
GROUND = (0.22, 0.3, 1.0, 1.0)


@dataclass
class Frame:
    cells: list  # (red, green, blue) for each cell, row by row
    png: bytes

    def within(self, region):
        left, top, right, bottom = region
        return [
            self.cells[row * COLUMNS + column]
            for row in range(round(top * ROWS), round(bottom * ROWS))
            for column in range(round(left * COLUMNS), round(right * COLUMNS))
        ]


def reduce(darkroom, png):
    data = darkroom.evaluate(
        REDUCE, {"png": base64.b64encode(png).decode(), "columns": COLUMNS, "rows": ROWS}
    )
    return Frame([tuple(data[i:i + 3]) for i in range(0, len(data), 4)], png)


def changed(before, after, region=WHOLE):
    """The share of the region whose colour moved more than a still scene flickers."""
    pairs = list(zip(before.within(region), after.within(region)))
    moved = sum(1 for a, b in pairs if max(abs(x - y) for x, y in zip(a, b)) > 12)
    return moved / len(pairs)


def crystal(frame, region=WORLD):
    """The share of the region with the colour of the blue crystal block.

    The crystal glows, so it keeps this colour as the weather and the hour
    change. Sky, sea and the other blocks of the starting hotbar never have it.
    """
    cells = frame.within(region)
    lit = sum(1 for red, green, blue in cells if blue >= 200 and red <= 110 and blue - green >= 40)
    return lit / len(cells)


def flat(frame):
    """How much of the picture is its commonest colour. A canvas nobody drew on is all of it."""
    counts = {}
    for cell in frame.cells:
        shade = tuple(channel >> 4 for channel in cell)
        counts[shade] = counts.get(shade, 0) + 1
    return max(counts.values()) / len(frame.cells)


def settle(see, quiet=0.01, seconds=1.0, patience=30.0):
    """Wait for the view to hold still. Returns the last frame and whether it did."""
    deadline = time.monotonic() + patience
    held = time.monotonic()
    last = see()
    while time.monotonic() < deadline:
        time.sleep(0.2)
        frame = see()
        if changed(last, frame) > quiet:
            held = time.monotonic()
        elif time.monotonic() - held >= seconds:
            return frame, True
        last = frame
    return last, False
