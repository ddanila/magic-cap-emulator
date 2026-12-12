# DataRover 840 / Magic Cap Emulator

[![DataRover CI](https://github.com/ddanila/magic-cap-emulator/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ddanila/magic-cap-emulator/actions/workflows/ci.yml)
[Changelog](CHANGELOG.md)

The first emulator for the
[General Magic DataRover 840](https://pdamuseum.eu/pda/datarover840/), a 1998
MIPS handheld running Magic Cap 3.1.

The emulator is a MAME driver, developed in the `custom` branch of
[ddanila/mame](https://github.com/ddanila/mame). This companion repository
contains the [native macOS and iOS apps](#native-macos-and-ios-apps),
setup tools, automated regressions, and reverse-engineering notes.

![The emulated DataRover 840 booting Magic Cap 3.1 and touring the desk, Stamps drawer, Hallway, Downtown and the Internet Center](docs/media/datarover-tour.gif)

*Magic Cap 3.1 at its native 480×320 resolution. The tour is driven by a
deterministic touchscreen script; see
[how the demo is recorded](docs/demo.md).*

## Two DataRovers, one Beam, and one fax

![Sam Altman Beams his name card and sends a parody job invitation by fax to Danila Sukharev](docs/media/datarover-beam-fax-demo.gif)

Two real emulator instances discover each other over IrDA, transfer Sam's
name card, then connect their built-in software modems and send a two-page
fax. The invitation is explicitly marked as a parody for this historical
device. The complete scenario—including the real Notebook page, modem link,
checks, and GIF recording—is reproducible with
[`tools/paired_demo.py`](tools/paired_demo.py); see the
[recording notes](docs/demo.md#paired-beam-and-fax-demo).

## What works

The emulator boots the original DataRover 840 ROM into the interactive Magic
Cap workbench. Highlights include:

- touchscreen, persistent storage, suspend/wake, batteries, and sound;
- PC Cards, serial PCLink package installation, and IrDA beaming;
- the built-in telephone and fax paths, including two-emulator calls;
- networking through PC Card modem, EtherLink III, and the built-in modem;
- automated regressions for the implemented hardware and user workflows.

For the complete subsystem-by-subsystem status and known hardware boundaries,
see [`PLAN.md`](PLAN.md). For the machine's history and the project's
verification approach, see [`docs/background.md`](docs/background.md).

## Quick start

The setup guide has two explicit dependency tiers for macOS and
Debian/Ubuntu:

- [Build and run](docs/mame-bringup.md#1-build-and-run) — the short list for
  using the emulator.
- [Full development and verification](docs/mame-bringup.md#2-full-development-and-verification)
  — regression, networking, media, debugging, cross-binutils, Ghidra, and
  other analysis tools.

The short setup sequence is:

```sh
# 1. From any directory, clone this repo and the MAME fork side by side
git clone https://github.com/ddanila/magic-cap-emulator.git
git clone --branch custom https://github.com/ddanila/mame.git

# 2. Mirror and checksum-verify the research inputs (ROMs, packages, manuals).
#    They are copyrighted abandonware and are never committed to this repo;
#    the mirror defaults to a magic-cap-assets directory next to the clones.
cd magic-cap-emulator
tools/check.py preflight
tools/fetch_assets.sh all

# 3. Build only the DataRover driver (much faster than a full MAME build)
cd ../mame
PATH="/usr/lib/ccache:$PATH" \
  make SUBTARGET=datarover \
  SOURCES=src/mame/skeleton/datarover.cpp \
  REGENIE=1 \
  NO_USE_PORTAUDIO=1 \
  -j"$(nproc)"

# 4. Launch the SDL emulator (for the native Apple apps, see below)
cd ../magic-cap-emulator
tools/start_manual.sh
```

## Native macOS and iOS apps

Both apps share a MAME core and a Metal display. Use the pointer on a Mac
or touch the screen on an iPhone. The apps save a checkpoint when you
leave and resume from it when you return.

On an Apple silicon Mac, complete steps 1–3 above to prepare the sibling
MAME checkout, generated headers and ROM. Install Xcode, CMake, Meson,
Ninja and pkg-config. From the `magic-cap-emulator` directory, build the
[network dependencies](docs/apple-bridges.md#building-the-apple-targets)
once for both apps.

```sh
apple/DataRover/scripts/build-network-deps.sh
```

- **macOS** — Run `tools/build_mac_swift_app.sh && open build/DataRover.app`.
- **iOS** — Open `apple/DataRover/DataRover.xcodeproj` in Xcode, select
  the `DataRover` scheme and run it on an arm64 iPhone simulator or device.

Choose **Import ROM** and select `magiccap-usa.image` from
`../magic-cap-assets/roms/datarover840/`. For a physical iPhone, copy the
image to Files first. See the [Apple app guide](docs/apple-shell.md) for
controls, saves and recovery.

### Install packages and get online

Select the General Magic logo and choose **Load package…** or use
**File → Install Package…** on macOS. Pick a `.pkg` file, then open the
computer in Magic Cap’s Storeroom to start the PCLink transfer. Accept
the installation prompts inside Magic Cap.

| 1. In the Hallway, scroll right and open the Storeroom door. | 2. Tap the computer below the Directory to start the transfer. |
| --- | --- |
| ![Magic Cap Hallway with the Storeroom door on the left](docs/media/hallway-storeroom.png) | ![Storeroom with the PCLink computer on the left beside the shelves](docs/media/storeroom-computer.png) |

Guest networking starts off. To browse the web, choose **Install Web Browser**
in the logo menu and relaunch the app when prompted. Choose the same command
again and open the Storeroom computer to receive Web Browser 4.0,
MagicJavaScript and the EtherLink III driver. Follow the in-app checklist
to set up the provider and home location, then open `http://10.0.2.2/`
in the guest browser. The [networking guide](docs/apple-bridges.md#web-browser-40-and-the-web-proxy)
covers the proxy and how to resume interrupted transfers.

## First boot

At the welcome screen, click the display, then click the three calibration
targets: upper-left, lower-right, and center. This opens the Magic Cap
workbench. **End** is the power button.

By default, the tools expect the MAME fork at `../mame` and keep ROMs,
persistent state, and generated artifacts in `../magic-cap-assets`. Both
locations are configurable; see the
[full setup guide](docs/mame-bringup.md).

## Local checks

With the [verification dependencies](docs/mame-bringup.md#2-full-development-and-verification)
installed, run `tools/check.py` from this repository to reproduce the fast
CI checks. No ROM or compiled emulator is required. After building, run
`tools/check.py smoke` to validate all four models or `tools/check.py rom`
to include serial boot, battery and desktop checks. See
[automated checks](docs/mame-bringup.md#automated-checks) for custom paths.

## Documentation

Start with:

- [Project background](docs/background.md) — the hardware, ROM, history, and
  verification philosophy.
- [Setup and verification](docs/mame-bringup.md) — prerequisites, building,
  running, and the regression suite.
- [Status and plan](PLAN.md) — detailed implementation coverage and known
  boundaries.
- [User-guide coverage](docs/user-guide.md) — product workflows exercised by
  the emulator.

For earlier implementation decisions, see the [Apple development archive](docs/superpowers/README.md).

Technical deep dives:

- **Core hardware:** [ROM layout](docs/rom-layout.md),
  [memory map and Magic Bus](docs/memory-map.md),
  [Betty ASIC](docs/betty-registers.md), [TX39 CPU](docs/tx39-cpu.md), and
  [power management](docs/power-wake.md).
- **Connectivity:** [PCLink](docs/pclink.md), [IrDA](docs/irda.md),
  [PC Card modem](docs/modem.md), [built-in modem](docs/builtin-modem.md),
  [EtherLink III](docs/etherlink.md), and
  [TLS browsing](docs/oldvcr-tls.md).
- **Research and development:** [developer archives](docs/developer-archives.md),
  [development ROMs](docs/dev-rom.md), and
  [local analysis tooling](docs/local-tooling-handoff.md).

## Repo layout

```
apple/      native macOS and iOS apps and shared Swift packages
docs/       RE notes and acceptance maps
docs/media/ README screenshots, animations and source media
tools/      automated regression harnesses and analysis scripts
tests/      unit tests for the tools, with captured serial fixtures
roms/       optional git-ignored compatibility path; persistent assets live in the sibling asset tree
```

Driver development happens in the MAME fork at
[ddanila/mame](https://github.com/ddanila/mame) (cloned as a sibling of this
repo, `../mame`, work happens on the `custom` branch, never on `master`);
this repo also contains the native apps, notes, tools and tests.

## Contributors

[Matt Kevan](https://github.com/MattKevan) built the native macOS and iOS
apps, the shared DataRover core and the in-app package and web browser
installers. His work came from his [emulator fork](https://github.com/MattKevan/magic-cap-emulator)
and [MAME custom branch](https://github.com/MattKevan/mame/tree/custom).

## License

MIT — see [`LICENSE.md`](LICENSE.md). MAME driver code follows MAME's
licensing; ROM images remain © General Magic and are not distributed here.
