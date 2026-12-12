#!/usr/bin/env python3
"""Boot with a 3C589 and save its state, without a network or prepared NVRAM."""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ASSETS = Path(os.environ.get("MAGIC_CAP_ASSETS", ROOT.parent / "magic-cap-assets"))
SYSTEM = "datarover840"


def check(mame: Path, rompath: Path) -> None:
    # Registering empty packet buffers used to abort device_start. A clean
    # run must reach the card and produce a state file in a fresh directory.
    with tempfile.TemporaryDirectory(prefix="etherlink-start-") as tmp:
        work = Path(tmp)
        script = work / "card.lua"
        script.write_text('if manager.machine.devices[":pccard1:3c589"] then print("CARD_READY") end\n')
        result = subprocess.run(
            [mame.resolve(), SYSTEM, "-noreadconfig", "-rompath", rompath.resolve(),
             "-pccard1", "3c589", "-networkprovider", "none", "-autosave",
             "-autoboot_delay", "0", "-autoboot_script", script,
             "-video", "none", "-sound", "none", "-videodriver", "dummy",
             "-audiodriver", "dummy", "-nothrottle", "-skip_gameinfo", "-seconds_to_run", "1"],
            cwd=work, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60,
        )
        state = work / "sta" / SYSTEM / "auto.sta"
        if (result.returncode or b"CARD_READY" not in result.stdout
                or not state.is_file() or not state.stat().st_size):
            raise RuntimeError(f"3C589 startup or autosave failed (exit {result.returncode})\n"
                               + result.stdout.decode(errors="replace"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mame", type=Path, default=ROOT.parent / "mame/datarover")
    parser.add_argument("--rompath", type=Path, default=ASSETS / "roms")
    args = parser.parse_args()
    try:
        check(args.mame.expanduser(), args.rompath.expanduser())
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        sys.exit(f"FAIL: {error}")
    print("PASS: EtherLink III startup and autosave")
