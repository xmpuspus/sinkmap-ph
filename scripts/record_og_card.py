"""Take the picture that shared links show (web/og-card.png) from the real map.

  python3 web/serve.py &
  python3 scripts/record_og_card.py
"""

from __future__ import annotations

import subprocess
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "web" / "og-card.png"
URL = "http://localhost:8788"


def ab(*args):
    subprocess.run(["agent-browser", *args], capture_output=True, check=False)


def main():
    ab("set", "viewport", "1200", "630")
    ab("open", URL)
    ab("wait", "3500")
    # The finding panel covers the middle of a picture this small, so close it.
    ab("eval", "document.getElementById('rail-min').click();window.map.jumpTo({center:[121.35,13.1],zoom:5.35})")
    ab("wait", "3000")
    ab("screenshot", str(OUT))
    ab("set", "viewport", "1280", "800")
    print(f"wrote {OUT} ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
