# Build and run the DataRover

The emulator uses the `custom` branch of [ddanila/mame](https://github.com/ddanila/mame/tree/custom).
Keep the two checkouts side by side. Commands below run from the
`magic-cap-emulator` directory after cloning. For Apple app setup,
complete the build first, then follow the [native app guide](apple-shell.md).

## Host prerequisites

### 1. Build and run

#### macOS

Install Xcode Command Line Tools and Homebrew, then run

```sh
brew install sdl3 pkg-config coreutils unar unshield
```

`coreutils` supplies `nproc` and `sha256sum`. The asset tools also accept
`shasum`. For the native apps install Xcode and the
[Apple networking dependencies](apple-bridges.md#building-the-apple-targets).

#### Debian / Ubuntu

```sh
sudo apt-get update
sudo apt-get install \
  git build-essential python3 pkg-config libslirp-dev libglib2.0-dev \
  libsdl2-dev libsdl2-ttf-dev libfontconfig-dev libpulse-dev \
  libasound2-dev libxinerama-dev libxi-dev qt6-base-dev qt6-base-dev-tools qtchooser \
  ccache curl unzip gzip unar unshield
```

### 2. Full development and verification

For the quick checks, add Pillow, ImageMagick, libslirp and its development
files. The Ubuntu ImageMagick package also needs `rsvg-convert` for SVG input.
The commands below include optional dependencies for media, networking,
debugging and [static analysis](local-tooling-handoff.md).

#### macOS additions

```sh
brew install python pillow libslirp openssl imagemagick ffmpeg gifsicle tesseract llvm gdb openjdk@21
```

#### Debian / Ubuntu additions

```sh
sudo apt-get install python3-pil imagemagick librsvg2-bin \
  binutils-mips-linux-gnu gdb-multiarch openjdk-21-jdk \
  xvfb xdotool openssl slirp bubblewrap ffmpeg gifsicle tesseract-ocr
```

The X11 menu input check needs Xvfb and xdotool. The rootless built-in
modem bridge uses classic Slirp and bubblewrap on Linux. For MIPS symbols
and disassembly, cross-binutils alone suffice.

## Clone and build

```sh
git clone https://github.com/ddanila/magic-cap-emulator.git
git clone --branch custom https://github.com/ddanila/mame.git
cd magic-cap-emulator
export MAME_DIR="${MAME_DIR:-$PWD/../mame}"
export MAGIC_CAP_ASSETS="${MAGIC_CAP_ASSETS:-$PWD/../magic-cap-assets}"
tools/check.py preflight
```

Preflight lists missing build tools, packages and driver source.
It warns about other branches and compares the executable’s timestamp
with the DataRover driver, layout, shared core, EtherLink card and libslirp
module. These warnings are advisory. Detached revisions are allowed.
For a separate worktree, set `MAME_DIR` to its absolute path before running checks.

Build just the DataRover target. The subshell keeps your working directory
in the emulator repository. On macOS without `nproc`, use `sysctl -n hw.ncpu`.

```sh
(
  cd "$MAME_DIR" || exit 1
  PATH="/usr/lib/ccache:$PATH" make SUBTARGET=datarover \
    SOURCES=src/mame/skeleton/datarover.cpp REGENIE=1 \
    NO_USE_PORTAUDIO=1 -j"$(nproc)"
)
tools/check.py smoke
```

Rebuild after pulling MAME changes. An old binary may lack device tags
used by Lua and exit before a test can report its measurements.

### Prepare the ROM

```sh
tools/fetch_assets.sh all
"$MAME_DIR/datarover" -rompath "$MAGIC_CAP_ASSETS/roms" -verifyroms datarover840
```

The fetcher checks hashes and stores ROMs, packages, SDKs, reference tools
and manuals outside Git. The default US image is
`$MAGIC_CAP_ASSETS/roms/datarover840/magiccap-usa.image`. For other sets
see [ROM layout and checksums](rom-layout.md).

## Run Magic Cap

```sh
tools/start_manual.sh
```

Wait for the large top hat inside a circle and **Touch the screen to begin**.
The small bare hat is the splash screen. Tap the welcome scene, then calibrate
at upper left, lower right and center. **End** suspends and wakes the device.

| Launcher argument | Effect |
| --- | --- |
| `both` | Show the LCD and serial terminal together. A silent terminal is normal during Magic Cap boot. |
| `monitor` | Show the terminal. Select IDT mode separately as described below. |
| `snap` | Press F12 to write native images for each screen under `$MAGIC_CAP_ASSETS/captures`. |
| `fresh` | Move the current machine NVRAM to a timestamped backup and restart calibration. |
| `--` | Pass the following arguments directly to MAME. |

### Pointer and display

Choose **Tab → Video Options** to switch views. Keep the window near 3:2.
The launcher sets `-nokeepaspect -lightgun -lightgun_device lightgun` so
both axes and pen-down share one absolute pointer. Adding `-mouse` or
selecting the relative mouse can leave stale pen coordinates after Tab.

### Persistence and power

The launcher keeps configuration and NVRAM under
`$MAGIC_CAP_ASSETS/runtime/manual`. Set `MAGIC_CAP_NVRAM` to another root
containing `datarover840/` to use prepared state. Use a copy for experiments.
Machine settings persist independently in the configuration directory.

**Tab → Machine Configuration** controls batteries, AC power and the cover.
A missing cover can prevent the LCD from powering up. Toggle it after boot
to observe the [power response](power-wake.md#battery-levels).
By default the RTC advances by elapsed host time on resume. Choose
**RTC on resume → Freeze at saved value** for reproducible retained-state
runs. The development ROM tests use this setting unless given `--rtc host`.

A checkpoint preserves device state, including card buffers. It cannot
restore host processes or a live TCP connection. For network tests, boot
from a copy of configured NVRAM. Older checkpoints with the EtherLink
card attached may need a fresh boot after a driver update.

## Run the IDT monitor

Start `tools/start_manual.sh both`. Under **Tab → Machine Configuration**,
set **Power-on mode** to **IDT monitor** and reset. The UART A terminal
should show the [reference banner](../tests/data/idt-monitor.txt) and
`<IDT>` prompt. Enter `?` for help. Restore **Magic Cap** before the
next normal boot. If the shared heap no longer boots, use `fresh`.

## Automated checks

| Command | Scope | What you need |
| --- | --- | --- |
| `tools/check_links.py` | Local Markdown links, images and headings | Python and Git |
| `tools/check.py preflight` | Build prerequisites | MAME sources |
| `tools/check.py` | Links, Python tests, Apple C declarations and C++ host clock | Verification dependencies and MAME sources |
| `tools/check.py smoke` | Machine registration, CPU, display and ROM metadata for all four models | Built emulator, no ROM |
| `tools/check.py rom` | Quick and smoke checks, serial boot, battery, EtherLink startup and desk calibration | Optimized build and US retail ROM |

All `check.py` modes accept `--mame-dir PATH`. Individual scripts typically
accept `--mame` for the **executable** and `--rompath` for the ROM root.
Use the script’s `--help` for options and inputs. For example,

```sh
python3 tools/desk_regression.py --help
python3 tools/serial_regression.py --mame "$MAME_DIR/datarover" --checkpoint betty
```

The [documentation workflow](https://github.com/ddanila/magic-cap-emulator/actions/workflows/docs.yml)
checks local links without installing dependencies or contacting external
sites. It also runs on documentation-only changes.

The [DataRover workflow](https://github.com/ddanila/magic-cap-emulator/actions/workflows/ci.yml)
runs quick checks on relevant changes to the emulator repository. The
five-minute limit includes setup. **Run workflow** also builds the Linux
driver with libslirp and runs preflight and smoke checks within 20 minutes.
Use it after changes in the separate MAME fork. CI skips optimization for
speed, and never downloads ROMs. Use an optimized build for timed boot tests.

### Special inputs and troubleshooting

- **Artifacts.** Most harnesses keep logs, Lua and captures under
  `$MAGIC_CAP_ASSETS/runtime`. Select a separate configuration directory
  when experimenting with persistent settings.
- **Variants.** Serial and desk checks accept `--system` for the US,
  Japanese, flash and [development](dev-rom.md) sets. The Japanese ROM
  displays a localized dialog after calibration. Its desk signature differs.
- **Prepared state.** Phone, fax and sound scenarios can use a calibrated
  `--nvram-source`. For dial-up or Ethernet, use the matching provider
  and browser configuration. See [built-in modem](builtin-modem.md),
  [card modem](modem.md) and [EtherLink](etherlink.md).
- **Legacy cards.** Use a cleanly ejected Simulator card and a copy of
  NVRAM with `Translation.pkg` installed. See the [storage format and
  fixture notes](developer-archives.md#storage-cards-an-exact-os-visible-contract).
- **Network isolation.** The EtherLink startup check uses an isolated
  temporary directory, disabled networking and no preconfigured guest.
  The [HTTP test](etherlink.md#rootless-frame-transports) exercises actual traffic.

## Verified boot landmarks

| Stage | Expected observation |
| --- | --- |
| Reset | Execution starts at `0xbfc00000` and jumps to the ROM’s uncached alias. |
| Monitor | Toshiba ID `0x2200`, 4 MiB RAM, 4 KiB instruction cache, 1 KiB data cache. |
| Magic Cap | `BootCap` at `0x13c1d120`, splash, welcome and calibration. |
| Desk | Framebuffer `0x003f6a00` has lower-workbench signature `0x9dab458b`. The clock changes the full-screen checksum. |

For hardware measurements and timing limits see the [memory map](memory-map.md),
[CPU audit](tx39-cpu.md) and [status summary](../PLAN.md).

## Writing Lua automation

- **Read Dino registers at their physical addresses.** MAME's Lua program space
  is not translated, so `program:read_u32(0x10c00140)` reads the RTC while the
  kseg1 alias `0xb0c00140` returns `0xffffffff`. The existing harnesses use
  `0x10c0xxxx` for the same reason.
- **Keep a breakpoint action to one command.** `cpu.debug:bpset(addr, "1", "do
  d@0x300104=d@0x300104+1; g")` works; chaining two `do` commands before the
  `g` stops the machine at the first hit instead of continuing, which looks
  exactly like the code under test hanging.
- **`jal` cannot reach the whole ROM.** Its target keeps the top four address
  bits, so a stub in low DRAM must call `0x13e9xxxx` through `jalr` with the
  address built by `lui`/`ori`.
- **Forcing the PC only drives code that does not yield.** Setting
  `cpu.state["PC"]` runs a leaf-ish ROM function fine, but anything that waits
  on a task, timer, or scene never returns to the injected frame: the scheduler
  resumes other work and abandons it. See [`dev-rom.md`](dev-rom.md).
