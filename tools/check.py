#!/usr/bin/env python3
"""Check prerequisites, run fast CI checks, or exercise a built DataRover."""
from __future__ import annotations

import argparse
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ROM_NAMES = {
    "datarover840": "magiccap-usa.image",
    "datarover840d": "magiccap-usa-dev.image",
    "datarover840f": "magiccap-usa.image",
    "datarover840j": "magiccap-japan.image",
}


def checkout_warnings(mame: Path) -> list[str]:
    warnings = []
    if (mame / ".git").exists() and shutil.which("git"):
        branch = subprocess.run(
            ["git", "-C", mame, "branch", "--show-current"],
            capture_output=True, text=True, check=False,
        ).stdout.strip()
        # Detached revisions are useful for reproducing older builds.
        if branch and branch != "custom":
            warnings.append(f"MAME is on {branch!r}. Expected ddanila/mame custom. "
                            "Use --mame-dir to select another worktree.")
    binary = mame / "datarover"
    if binary.is_file():
        built = binary.stat().st_mtime_ns
        for pattern in ("mame/skeleton/datarover.*", "mame/layout/datarover*.lay",
                        "devices/bus/pccard/3c589.*", "osd/modules/netdev/slirp.cpp",
                        "libdatarover/*.cpp", "libdatarover/*.h"):
            for source in (mame / "src").glob(pattern):
                if source.stat().st_mtime_ns > built:
                    warnings.append(f"{binary} is older than {source.relative_to(mame)}. "
                                    "Rebuild before running driver checks.")
                    return warnings
    return warnings


def prerequisites(mode: str, mame: Path) -> list[str]:
    missing = []
    if mode in ("preflight", "quick", "rom"):
        commands = ["c++", "pkg-config"]
        packages = []
        if mode == "preflight":
            commands.append("make")
            packages.extend(["sdl3"] if sys.platform == "darwin" else ["sdl2", "SDL2_ttf"])
            if sys.platform.startswith("linux"):
                packages.extend(["fontconfig", "libpulse", "alsa", "xi", "xinerama", "slirp"])
            if not (mame / "src/mame/skeleton/datarover.cpp").is_file():
                missing.append(f"DataRover driver in {mame} (use ddanila/mame custom)")
        else:
            commands.append("git")
            packages.append("slirp")
            if importlib.util.find_spec("PIL") is None:
                missing.append(f"Pillow for {sys.executable}")
            if not (shutil.which("magick") or shutil.which("convert")):
                missing.append("ImageMagick (magick or convert)")
            if not shutil.which("magick") and sys.platform.startswith("linux"):
                commands.append("rsvg-convert")
            core = mame / "src/libdatarover"
            for name in ("datarover_core.h", "tests/host_clock.cpp"):
                if not (core / name).is_file():
                    missing.append(f"{core / name} (use ddanila/mame custom)")
        missing.extend(tool for tool in commands if not shutil.which(tool))
        if shutil.which("pkg-config"):
            for package in packages:
                if subprocess.run(["pkg-config", "--exists", package]).returncode:
                    missing.append(f"pkg-config module {package} (development files)")
    if mode in ("smoke", "rom"):
        binary = mame / "datarover"
        if not binary.is_file() or not os.access(binary, os.X_OK):
            missing.append(f"executable {binary} (build the DataRover target first)")
    return missing


def check_machines(xml: bytes) -> None:
    root = ET.fromstring(xml)
    for name, rom in ROM_NAMES.items():
        machine = root.find(f"machine[@name='{name}']")
        if machine is None or machine.get("runnable") == "no":
            raise ValueError(f"{name}: missing or not runnable")
        for path in (
            "chip[@type='cpu'][@tag='maincpu'][@name='Toshiba R3900']",
            "display[@tag='screen'][@type='lcd'][@width='480'][@height='320']",
            f"rom[@region='maincpu'][@name='{rom}']",
        ):
            if machine.find(path) is None:
                raise ValueError(f"{name}: missing {path}")


def run(*args, **kwargs):
    print("+", *args, flush=True)
    return subprocess.run(args, cwd=ROOT, check=True, **kwargs)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", nargs="?", default="quick",
                        choices=("preflight", "quick", "smoke", "rom"),
                        help="build dependencies, CI checks (default), driver metadata, or all checks plus ROM boot")
    parser.add_argument("--mame-dir", type=Path, default=os.getenv("MAME_DIR", ROOT.parent / "mame"))
    args = parser.parse_args()
    mame = args.mame_dir.expanduser().resolve()
    binary = mame / "datarover"
    for warning in checkout_warnings(mame):
        print(f"Warning: {warning}", file=sys.stderr)
    missing = prerequisites(args.mode, mame)
    if missing:
        for item in missing:
            print(f"Missing: {item}", file=sys.stderr)
        print("See docs/mame-bringup.md for prerequisites.", file=sys.stderr)
        return 1
    if args.mode == "preflight":
        print("DataRover build prerequisites found.")
    if args.mode in ("quick", "rom"):
        run(sys.executable, "tools/check_links.py")
        run(sys.executable, "-m", "unittest", "discover", "-s", "tests")
        run(sys.executable, "tools/check_core_abi.py", "--mame-dir", mame)
        with tempfile.TemporaryDirectory() as tmp:
            clock = Path(tmp) / "host_clock"
            run("c++", "-std=c++20", mame / "src/libdatarover/tests/host_clock.cpp", "-o", clock)
            run(clock)
    if args.mode in ("smoke", "rom"):
        run(binary, "-noreadconfig", "-validate", "datarover*", timeout=60)
        result = run(binary, "-noreadconfig", "-listxml", "datarover*",
                     stdout=subprocess.PIPE, timeout=60)
        check_machines(result.stdout)
        print("PASS: four DataRover machines, CPUs, displays and ROM definitions")
    if args.mode == "rom":
        for test in ("serial_regression", "host_battery_regression", "etherlink_startup", "desk_regression"):
            run(sys.executable, f"tools/{test}.py", "--mame", binary)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, ET.ParseError, subprocess.SubprocessError) as error:
        sys.exit(f"Check failed: {error}")
