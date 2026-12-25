"""Pair Kani's optional timing messages within a single worker and log."""

import re
import sys
from pathlib import Path


def kani_timings(text):
    pending = {}
    for match in re.finditer(
        r"^(?:Thread ([0-9]+): )?(?:Checking harness ([\w:]+)\.\.\.|"
        r"Verification Time: ([0-9]+(?:\.[0-9]+)?)s)\r?$", text, re.M
    ):
        worker, harness, seconds = match.groups()
        if harness:
            pending[worker] = harness
        elif worker in pending:
            yield pending.pop(worker), seconds


if __name__ == "__main__":
    for path in sys.argv[1:]:
        for harness, seconds in kani_timings(Path(path).read_text(encoding="utf-8", errors="replace")):
            milliseconds = max(1, int(float(seconds) * 1000 + 0.5))
            print(f"{harness}\t{milliseconds}")
