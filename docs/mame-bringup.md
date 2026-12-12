# MAME bring-up and verification

The DataRover driver lives on the `custom` branch of the
[`ddanila/mame`](https://github.com/ddanila/mame) fork. Keep the fork as a
sibling of this repository, and keep all ROMs, SDK files, captures, and logs
in the persistent asset tree — the sibling `../magic-cap-assets` by default,
or wherever the `MAGIC_CAP_ASSETS` environment variable points. No
copyrighted or generated binary is committed to either repository.

Command examples here and in the other docs assume the repository root as the
working directory and write the asset tree as `$MAGIC_CAP_ASSETS`. To follow
them literally, export it once per shell:

```sh
export MAGIC_CAP_ASSETS="${MAGIC_CAP_ASSETS:-$PWD/../magic-cap-assets}"
```

## Host prerequisites

Choose one of the two tiers below. The first is enough to follow the README
from clone through interactive use. The second adds everything used by this
repository's automated verification and reverse-engineering workflows.

### 1. Build and run

This is the short list for people who only want to build the DataRover driver,
fetch its assets, and start the emulator.

#### macOS

Install the Xcode Command Line Tools, then:

```sh
xcode-select --install
brew install sdl3 pkg-config coreutils unar unshield
```

macOS already supplies Git, Python 3, `curl`, `unzip`, and `gzip`.
`coreutils` supplies `sha256sum` and `nproc`; the repository tools also accept
the native `shasum` where appropriate. `unar` and `unshield` extract the
archived research inputs fetched by `tools/fetch_assets.sh all`.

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

Install the build-and-run tier above first. These additional packages support
the regression harnesses, local networking, protocol inspection, OCR and demo
generation, MIPS disassembly, and debugging.

#### macOS additions

```sh
brew install \
  python pillow pkg-config libslirp \
  openssl imagemagick ffmpeg gifsicle tesseract \
  llvm gdb openjdk@21
```

The Linux/X11 touch-menu regression and the rootless built-in-modem bridge
require Linux-specific tools (`Xvfb`, `xdotool`, classic `slirp`, and
`bubblewrap`) and cannot run fully on macOS. The remaining headless
regressions run on both platforms.

#### Debian / Ubuntu additions

```sh
sudo apt-get install \
  python3-pil \
  binutils-mips-linux-gnu gdb-multiarch openjdk-21-jdk \
  xvfb xdotool openssl slirp bubblewrap \
  imagemagick librsvg2-bin ffmpeg gifsicle tesseract-ocr
```

The cross-GCC packages are not required. `binutils-mips-linux-gnu` supplies
the `readelf`, `nm`, and `objdump` tools used for static analysis.

#### Ghidra and optional analysis tools

The development commands above install a 64-bit JDK 21. Download and unpack
the official [Ghidra release](https://github.com/NationalSecurityAgency/ghidra/releases),
then make the GUI launcher and headless analyzer available on `PATH` as
`ghidra` and `ghidra-analyze-headless`. The
[local analysis tooling guide](local-tooling-handoff.md) documents the
verified Ghidra setup, the optional Python analysis environment, and a broader
toolbox for C++, MIPS, binary, filesystem, network, serial, and media work.

Mirror the checksum-managed core inputs (ROMs, selected packages, Windows
reference tools, manuals, and both SDK archives) with one command. See
[`rom-layout.md`](rom-layout.md) for what each file is; feature-specific
documents give acquisition steps for additional packages and fixtures:

```sh
tools/fetch_assets.sh all
```

The resulting MAME ROM must be:

```text
$MAGIC_CAP_ASSETS/roms/datarover840/magiccap-usa.image
```

## Clone and build

Clone both repositories side by side, in any parent directory:

```sh
git clone https://github.com/ddanila/magic-cap-emulator.git
git clone --branch custom https://github.com/ddanila/mame.git
```

From the emulator repository, run `tools/check.py preflight` before compiling.
It lists missing tools, development packages and driver sources together.
On Linux it checks the networking-enabled build, including libslirp. The
macOS check assumes the Homebrew SDL3 installation above.

Build only the DataRover driver:

```sh
cd ../mame
PATH="/usr/lib/ccache:$PATH" \
  make SUBTARGET=datarover \
  SOURCES=src/mame/skeleton/datarover.cpp \
  REGENIE=1 \
  NO_USE_PORTAUDIO=1 \
  -j"$(nproc)"
```

(On macOS without coreutils, replace `$(nproc)` with
`$(sysctl -n hw.ncpu)`.)

This produces `../mame/datarover`. The scoped build is the normal
edit-build-run loop; a full MAME build is unnecessary.

The fork's `custom` branch carries the DataRover native-shell patch (window
title, menubar, pointer confinement, and warning dialogs). Rebuild with
`SUBTARGET=datarover` as above to pick up UI changes — the option names the
subtarget that compiles the patched shell in.

## Run Magic Cap

For interactive play, the native macOS app is the default path
([`apple-shell.md`](apple-shell.md)); `tools/start_manual.sh` wraps everything
below for CLI sessions (views, persistent state in the assets tree, pointer
alignment) — see its header for modes. Set `MAGIC_CAP_NVRAM` to an NVRAM root
containing `datarover840/` when an interactive session should use a prepared
state instead of the default manual state. The rest of this section documents
the underlying invocation.

The default power-on mode is Magic Cap and the default view is the handheld
LCD:

```sh
cd ../mame
./datarover datarover840 \
  -rompath "$MAGIC_CAP_ASSETS/roms" \
  -window -skip_gameinfo -nokeepaspect -view LCD \
  -lightgun -lightgun_device lightgun
```

Boot first shows a small bare top hat. That is only the early splash. The
interactive welcome scene is the larger hat inside a dark circle with
`Magic Cap™` and `Touch the screen to begin`. Click it, then click the three
calibration targets in order: upper-left, lower-right, center. The verified
result is the Magic Cap 3.1.2j workbench. **Machine Configuration** carries
**Main battery**, **Backup battery**, **AC adapter** and **Battery cover**
settings for exercising the OS's power paths; the defaults are healthy readings
taken from the ROM's own calibration records, on battery power with the cover
fitted (see [`power-wake.md`](power-wake.md#battery-levels)). Removing the cover
before power-on leaves the machine unable to bring the display up, which is why
the regression toggles it mid-session.

Keep the fork checkout in step with this repository. Harnesses that reference
driver devices by tag — `magicbus_probe.py` names the Magic Bus keyboard's
ioport, for instance — fail against a stale build with an unhelpful "no counts
reported", because the Lua lookup throws before anything is measured. Rebuild
after pulling the fork.

Machine configuration changes made interactively — or from a Lua script —
persist into the cfg directory, so a stray setting can silently affect later
runs. Every headless harness here passes its own `-cfg_directory` for that
reason.

### Save-state coverage

The machine is `MACHINE_SUPPORTS_SAVE`, and the modeled driver state is
registered with `save_item`, including the PC Card modem's configuration
option, 16550 registers, 64 KiB circular receive buffer and indices, pending
transmit interrupt, and Glacier READY/IREQ level. A state saved with the modem
present restores continuous card presence; it no longer manufactures a
remove/insert edge. For compatibility, selecting the optional modem while
loading a state whose saved CD pins describe an empty slot remains a genuine
insertion and is signaled as such.

`tools/modem_save_regression.py` writes distinctive UART state, supplies four
host bytes, consumes one, saves, corrupts every group, reloads, and proves the
three remaining bytes, divisor/register values, RX-then-TX interrupt priority,
READY/IREQ transition, and absence of new card-detect edges. A host PTY peer
or Slirp process is external to MAME and is not serialized.

`-lightgun -lightgun_device lightgun` maps the host pointer to one absolute
SDL lightgun device. The driver binds X, Y, and pen-down to that same device;
do not add `-mouse` or use `-lightgun_device mouse`, because that mixes
absolute and relative input state and can leave the pen position stale after
closing MAME's Tab menu. `-nokeepaspect` makes the screen fill the window so
the crosshair and host cursor agree at any window size (keep the window near
3:2 to avoid distortion). Press **End** for the DataRover power button; a
normal press enters suspend-to-RAM rather than destroying the battery-backed
heap, and another press wakes the CPU.

The driver exposes three video views under **Tab → Video Options**:

- `LCD` — the handheld display and default view.
- `Serial terminal` — the UART terminal only.
- `LCD and serial terminal` — both surfaces side by side.

A black terminal with a blinking green cursor is normal during automatic
Magic Cap boot: the production path does not print the IDT banner. It does not
mean the LCD framebuffer is black. Do not use `-video none` for an interactive
run; that option is only for headless tests.

## Run the IDT monitor

Start MAME, open **Tab → Machine Configuration**, change **Power-on mode** to
`IDT monitor`, reset the machine, and choose the `Serial terminal` view. The
current serial checkpoint is:

```text
IDT System Integration Manager Ver. 4.0 Feb, 1992
Copyright 1992 Integrated Device Technology, Inc.
Modifications - Copyright 1997 General Magic, Inc.
*** Hosted Version 4.23 Dec 5, 1997 ***
Profiler initialized
Memory: 4194304 (0x400000), Icache: 4096 (0x1000), Dcache: 1024 (0x400)
Toshiba Core - id: 0x2200
Platform: Apollo
For help enter '?'
<IDT>
```

The terminal keyboard is connected to UART A, so monitor commands can be
entered at the prompt.

## Automated checks

Run these commands from the emulator repository. Pick the check that
matches what you have installed.

| Command | What it checks | Requires |
| --- | --- | --- |
| `tools/check.py preflight` | Compiler, make, pkg-config modules and driver source | MAME source checkout |
| `tools/check.py` | Python tests, Apple C declarations and C++ host clock | Verification dependencies and MAME source |
| `tools/check.py smoke` | MAME validation and the CPU, LCD and ROM declarations of all four models | Built emulator, no ROM |
| `tools/check.py rom` | Fast checks and smoke test, then serial boot, host battery and desk calibration | Normal optimized build and retail US ROM |

All modes accept `--mame-dir PATH` or `MAME_DIR` to override `../mame`.
Point it at the checkout containing `src/libdatarover` on the `custom`
branch. The ROM checks use `MAGIC_CAP_ASSETS` and the existing regression
artifact directories. An unoptimized CI build can exceed boot timeouts.

The [DataRover workflow](https://github.com/ddanila/magic-cap-emulator/actions/workflows/ci.yml)
runs the Python unit suite on pushes and pull requests to `main` that
change tools, tests, the signature fixture, the Apple C interface or the
workflow. It checks the Apple declarations against the MAME `custom` branch
and builds and runs the C++ host clock test. These checks have a five-minute
limit. A newer run on the same branch or pull request cancels the previous one.

Choose **Run workflow** on that page to also compile the Linux DataRover
target and validate all four machine definitions.
This is useful after a change to the sibling MAME repository, which does
not trigger this workflow. The manual run has a 20-minute limit including
the fast checks. It disables optimization and the Qt debugger to save time.
The build enables libslirp and runs the same preflight and smoke checks
as the local runner. The Python suite also exercises the standalone bridge.
Neither mode downloads a ROM. Run the boot and hardware regressions below
locally with your asset tree.

Validate the driver and ROM definition:

```sh
cd ../mame
./datarover -validate datarover840
./datarover -rompath "$MAGIC_CAP_ASSETS/roms" \
  -verifyroms datarover840
```

Run the analysis-tool unit tests and exact serial checkpoint comparison:

```sh
python3 -m unittest discover -s tests -v
python3 tools/serial_regression.py
python3 tools/serial_regression.py --checkpoint betty
python3 tools/uart_b_probe.py
python3 tools/desk_regression.py
python3 tools/menu_touch_regression.py
python3 tools/touch_alignment_regression.py
python3 tools/power_regression.py
python3 tools/password_wake_regression.py
python3 tools/sound_regression.py
python3 tools/sound_regression.py --checkpoint dma
python3 tools/sound_input_regression.py
python3 tools/sound_controls_regression.py
# Requires a personalized NVRAM that resumes at the ordinary Desk:
python3 tools/sound_stamp_regression.py \
  --nvram-source "$MAGIC_CAP_ASSETS/runtime/manual/nvram"
python3 tools/sound_assignment_regression.py \
  --nvram-source "$MAGIC_CAP_ASSETS/runtime/manual/nvram"
python3 tools/telecom_regression.py
python3 tools/telecom_regression.py --continuous
python3 tools/telecom_regression.py --no-loopback
python3 tools/telecom_regression.py --dial-tone
python3 tools/telecom_regression.py --dtmf
python3 tools/telephone_line_regression.py
python3 tools/telephone_line_regression.py --pulse
python3 tools/telephone_bridge_regression.py
python3 tools/builtin_modem_regression.py \
  --nvram-source /path/to/a/passing/combined-browser/run/nvram
python3 tools/data_modem_pair_regression.py \
  --nvram-source /path/to/a/passing/combined-browser/run/nvram
# Requires the provider's home location to be mapped to PPP dialup:
python3 tools/product_data_modem_regression.py \
  --nvram-source /path/to/a/provider-configured/run/nvram
# Bounded host-supplied response through the same built-in-modem path:
python3 tools/product_data_modem_regression.py \
  --nvram-source /path/to/a/provider-configured/run/nvram \
  --http-upstream-url https://example.com/magic-cap-small.html \
  --http-expected-text "Expected page text"
# Forward Magic Cap's live GET to an explicit host base:
python3 tools/product_data_modem_regression.py \
  --nvram-source /path/to/a/provider-configured/run/nvram \
  --http-upstream-base-url https://example.com/magic-cap/ \
  --http-expected-text "Expected page text"
# Requires calibrated NVRAM that resumes at the ordinary Desk:
python3 tools/telephone_ui_regression.py \
  --nvram-source "$MAGIC_CAP_ASSETS/runtime/manual/nvram"
python3 tools/incoming_call_regression.py \
  --nvram-source "$MAGIC_CAP_ASSETS/runtime/manual/nvram"
python3 tools/fax_receive_regression.py \
  --nvram-source "$MAGIC_CAP_ASSETS/runtime/manual/nvram"
python3 tools/fax_origin_regression.py \
  --nvram-source "$MAGIC_CAP_ASSETS/runtime/manual/nvram"
python3 tools/fax_pair_regression.py \
  --nvram-source "$MAGIC_CAP_ASSETS/runtime/manual/nvram"
# Longer relaunch/OCR check of the retained In-box fax and rendered page:
python3 tools/fax_pair_regression.py \
  --nvram-source "$MAGIC_CAP_ASSETS/runtime/manual/nvram" \
  --verify-stored-page
python3 tools/battery_regression.py
python3 tools/power_outputs_regression.py
python3 tools/power_policy_regression.py
python3 tools/dino_clock_regression.py
python3 tools/dino_biu_regression.py
python3 tools/rtc_set_regression.py
python3 tools/magicbus_probe.py
python3 tools/magicbus_probe.py --two-accessories --require-clean
python3 tools/magicbus_hotplug_regression.py
python3 tools/magicbus_scsi_probe.py
python3 tools/ir_probe.py
python3 tools/beam_regression.py
python3 tools/beam_regression.py --item notebook
python3 tools/tx39_regression.py
python3 tools/tx39_refill_regression.py
python3 tools/tx39_clock_regression.py
python3 tools/tx39_timing_regression.py
python3 tools/tx39_power_mode_regression.py
python3 tools/tx39_branch_regression.py
python3 tools/tx39_debug_regression.py
python3 tools/pccard_regression.py
python3 tools/modem_save_regression.py
python3 tools/storage_card_regression.py
python3 tools/storage_backup_regression.py
# Requires a state made by installing Translation.pkg with pclink_regression:
python3 tools/storage_translation_regression.py \
  --nvram "$TRANSLATION_NVRAM"
python3 tools/pclink_regression.py
python3 tools/etherlink_regression.py \
  --nvram-source /path/to/provider-and-browser/nvram
python3 tools/https_proxy_regression.py \
  --nvram-source /path/to/proxy-rule-configured/nvram
# Long-running loopback proxy for interactive public HTTPS browsing:
python3 tools/https_proxy.py
python3 tools/modem_bridge.py --probe
python3 tools/modem_bridge.py --acceptance
python3 tools/devrom_tests.py
python3 tools/devrom_suites.py
python3 tools/devrom_command_t.py
```

All checks above except `menu_touch_regression.py` select MAME's SDL `dummy`
video and audio drivers as well as disabling emulated video/audio output.
They therefore run without creating a host GUI window. The touch check
intentionally creates a real MAME window inside Xvfb to exercise the Tab menu;
`tools/start_manual.sh` remains the CLI launcher — the SDL binary, for
driver-level and regression work. The native macOS app is now the default
interactive path for macOS users ([`apple-shell.md`](apple-shell.md)).

The serial harness writes generated configuration and logs under
`$MAGIC_CAP_ASSETS/runtime/serial-regression/`. Override its defaults with
`--mame`, `--rompath`, `--workdir`, or `--seconds`. The `betty` checkpoint
uses the monitor's `call` command to execute the ROM's own `BettyTest` at
`0x13c076b0`. A failed register readback enters the ROM's `StayHere` loop;
returning to the `<IDT>` prompt is therefore the acceptance condition.

The desk harness starts with a fresh isolated NVRAM directory, taps the
welcome scene and all three calibration targets, and verifies the native
framebuffer at `0x003f6a00`. Its exact `0x9dab458b` signature covers the
stable lower workbench area; the full-screen checksum is reported but not
used as an assertion because the clock is time-dependent. It also writes a
native LCD PNG. Every run keeps its Lua script, MAME output, NVRAM, and
snapshot under a timestamped directory in
`$MAGIC_CAP_ASSETS/runtime/desk-regression/`; no binary artifact is
written to this Git checkout.

The Linux-only menu-touch harness opens a real 720×480 MAME window under
Xvfb, presses and releases the pen, opens and closes the Tab menu with
separate key-down/key-up events, moves to a second point, and presses again.
It requires the effective X/Y/button bindings to all name lightgun 1 and
requires both coordinates plus pen-down to change after `menu_active` returns
to zero. Generated Lua, isolated NVRAM, and host logs remain under
`$MAGIC_CAP_ASSETS/runtime/menu-touch-regression/`.

The touch-alignment harness takes a fresh machine through initial calibration,
then opens Hallway → Controls → Screen and presses the real **adjust** control.
It resets debugger counters only after reaching that panel and requires one
new `CalibrationPad_Calibrate`, three `CalibrationPad_Touch` calls, one
`CommitCalibration`, and an exact return of the Screen panel below the live
status bar. All six native LCD snapshots, generated Lua, isolated NVRAM, and
MAME output remain under
`$MAGIC_CAP_ASSETS/runtime/touch-alignment-regression/`.

The sound-controls harness opens Hallway → Controls → Sound, overshoots both
ends of the volume slider with forty presses each, and verifies the thumb moves
default → maximum → off. It previews the same **contain** sound at both clamps
and analyzes their exact emulated-frame windows in MAME's WAV output: maximum
must be audible and off must suppress the peak by at least 10×. Screenshots,
WAV, generated Lua, isolated NVRAM and output remain under
`$MAGIC_CAP_ASSETS/runtime/sound-controls-regression/`.

The power harness is deliberately two processes, not a same-process shortcut.
It calibrates a fresh heap, enters normal VCC-off power-down, exits so only
battery-backed RAM/RTC survive, then relaunches that NVRAM. It observes the
ROM pass through `DeepDoze` and the retained shutdown's final
`WaitForPowerDown`, holds the on-button, and requires Dino's rising-edge latch
and live button status before proving execution has left the whole power-down
path with VCC restored. Generated Lua, both process logs, NVRAM, and three LCD
snapshots stay under
`$MAGIC_CAP_ASSETS/runtime/power-regression/`.

The password-wake harness independently starts from erased NVRAM, calibrates,
opens Controls → Privacy, enters the synthetic PIN `1234` twice, and advances
the prompt policy from **once per day** through **once per hour** to **every
time**. It then performs the same VCC-off, retained-RAM process boundary as the
power harness. On wake it requires the ROM's password decision and
`PasswordScene_OpenScene`, verifies that `9999` leaves the prompt
pixel-identical, enters `1234`, and requires a return to the Privacy panel with
the **every time** policy still visible. Its private NVRAM, generated Lua,
two logs and native LCD snapshots remain under
`$MAGIC_CAP_ASSETS/runtime/password-wake-regression/`.

The Beam harness starts two fresh communicators with isolated configuration
and NVRAM, calibrates and creates owner name cards for Alice and Bob, then
bridges their dedicated IrDA PTYs. It drives the real Magic Lamp → Beam UI,
pulses Dino's IrDA carrier input, and requires the sender to discover and
select `bob Receiver`. The default transfers `alice Sender`'s name card;
`--item notebook` instead opens the Desk Notebook and sends its displayed
page. The check decodes complete SIR frames, requires traffic and peer names
in both directions, and distinguishes the serialized bodies: a third
`alice Sender` identifies the name-card body, while the page carries the
ROM's `Note Card` label. Both runs require the receiver Inbox to advance to
two. A Linux PTY `EIO` after either emulator closes its slave is treated as
end-of-file, so normal teardown cannot preempt collection of the peer reports
and wire evidence; other PTY errors still fail the run. Raw wire captures,
both MAME logs, generated Lua, NVRAM, and UI snapshots remain under
`$MAGIC_CAP_ASSETS/runtime/beam-regression/`.

The sound harness boots with SDL's dummy audio backend and asks MAME to write
the mixed output to a persistent WAV capture. Its default `beep` checkpoint
verifies that the ROM's hardware-generated startup tone is present near 750 Hz
for roughly 60 ms. `--checkpoint dma` runs far enough into the boot for the OS
to play its chime through a continuously serviced SIB sound DMA ring and
requires a second audible segment lasting one to four seconds. The measured
segment is about 2.14 seconds; a single unrefilled 190 ms buffer pass now fails
the check. See [`betty-registers.md`](betty-registers.md). The emulated DAC
lands on the capture's second channel, so the analysis always picks the most
occupied channel.
The WAV, generated Lua, NVRAM, and log remain under
`$MAGIC_CAP_ASSETS/runtime/sound-regression/`.

The telephone-bridge harness starts two isolated IDT-monitor machines and a
local stream relay. Each continuous 64-word telecom DMA ring must receive the
other machine's distinct sample word in every slot. MAME starts after one
complete telecom word, waits at most 50 ms for later words, and falls back to
nonblocking startup after four misses; this keeps unequal host workloads
sample-aligned without hanging after a disconnect. The retained Lua, logs and
NVRAM remain under
`$MAGIC_CAP_ASSETS/runtime/telephone-bridge-regression/`. See
[`builtin-modem.md`](builtin-modem.md#external-pcm-bridge) for the reusable
relay and manual connection command.

The data-modem pair harness copies a provider-configured state into isolated
originating and answering peers, replays the shipping command roles and
process-clocks their external PCM at each 96-byte half-DMA boundary. It
requires both V.32 ROMs to lock their detectors, negotiate identical stable
rate payloads, enter data mode, switch to HDLC framing, complete LAPM
SABME/UA, report connected and retain their 48-word bidirectional DMA rings.
The product companion additionally requires Internet Center's dial-up and PPP
actors, the connection monitor, PPP output, answer-side ROM-queue delivery,
product-side PPP input, complete LCP/IPCP negotiation and an IPv4/TCP SYN from
`10.0.2.15:1024` to `10.0.2.2:8080`. The answer derives a valid SYN-ACK from
the randomized sequence and requires the browser's `GET / HTTP/1.0` with its
`Host` header, reassembles the request across ROM reads, and returns a
checksum-valid `HTTP/1.0 200 OK` plus deterministic HTML. The product-side
PPP counter gates completion, and Tesseract requires the response text in the
final Web Browser snapshot. Its trace classifies every PPP frame in each ROM
read, so concatenated control packets and retransmissions do not advance a
scripted response sequence. Artifacts remain under
`$MAGIC_CAP_ASSETS/runtime/product-data-modem-regression/`.

`--http-upstream-url` replaces the deterministic body with a host-fetched
HTTP(S) response. The adapter normalizes status, content type, length and
connection headers to HTTP/1.0, caps the complete application response at
16 KiB, preserves the
normalized bytes as `host-http-response.bin`, and requires caller-supplied
OCR text. This fixed-URL mode fetches before dialing.

`--http-upstream-base-url` performs the fetch only after the answer ROM
receives and reassembles Magic Cap's origin-form `GET`. It maps the request
path and query onto the configured base path, forwards `Accept` and
`User-Agent`, substitutes the upstream `Host`, and returns the same bounded
normalized response. The artifacts include `guest-http-request.bin`,
`host-http-target.txt`, and `host-http-response.bin`, proving the live
request-to-fetch handoff. The answer extracts the MSS advertised in Magic
Cap's SYN, sends no more than that many response bytes per packet, and advances
only on the exact cumulative ACK. It retains the last packet for request
retransmission, delays FIN briefly after the final data ACK, and holds the
result capture until the close handshake and a guest-side settle interval
complete. A 9,120-byte response passes in 18 segments without a disconnect
warning. This remains the bounded, single-request adapter.

`--slirp-network-acceptance` instead passes every complete guest IPv4
datagram through the answer ROM to a rootless libslirp instance. The helper
is compiled from repository source into
`$MAGIC_CAP_ASSETS/runtime/build`; `build-essential`, `pkg-config` and
`libslirp-dev` are sufficient, and no binary is committed. Its layer-2 shim
handles ARP, trims Ethernet padding and clamps host TCP windows for the old
guest stack. The deterministic server redirects `/` to `/second`, so success
requires two browser requests/TCP connections and OCR of the second page:

```sh
python3 tools/product_data_modem_regression.py \
  --reload-only \
  --nvram-source \
    "$MAGIC_CAP_ASSETS/runtime/product-data-modem-regression/<calibrated-run>/product/nvram" \
  --slirp-network-acceptance \
  --attempts 3
```

Use the immutable input from a known passing calibrated run. `--attempts`
bounds and retries the shipping ROM's timing-sensitive carrier acquisition;
each attempt keeps separate artifacts. The `slirp/guest/` and `slirp/host/`
directories contain the exact packet sequence for Scapy or conversion to pcap
for `tshark` and other offline inspection.

The paired-fax harness instead starts two ordinary retained-state machines,
creates and selects `Fax Peer` through the visible origin UI, and rings the
answerer from caller PCM position rather than an independent video frame. Its
central-office relay returns setup silence, holds the caller while the
answering UI enters modem mode, then OS-pauses whichever emulator leads the
call PCM count until its peer catches up. It requires bidirectional fax RX/TX
and HDLC, at least 64 origin `SendFaxImageData` and answer
`ReceiveFaxImageData` calls, zero ROM protocol/image-helper failures, changed
progress-window captures, and non-silent PCM in both directions. Artifacts
remain under
`$MAGIC_CAP_ASSETS/runtime/fax-pair-regression/`.
With `--verify-stored-page`, a copied receiver NVRAM is relaunched and
Tesseract must recognize the new In-box row, one-page fax stationery, and
rendered page. The original calibrated NVRAM remains untouched.

The TX39 harness executes signed and unsigned multiply and multiply/add
instructions from uncached RAM and verifies `rd`, `HI`, and `LO`. It also
checks Config's cache-size, writable-mask, and write-lock contract, then runs
a real `syscall` handler and RFE to prove Cache current/previous/old mode
stacking. Three aliasing physical words then prove two-way residency and LRU
replacement, DALc per-index locking, cache-only writes to a locked line,
`IndexLockBitClear`, and write-through store misses without allocation. Its
generated inputs and log remain under
`$MAGIC_CAP_ASSETS/runtime/tx39-regression/`; the CPU audit and
reference-manual download command are in
[`tx39-cpu.md`](tx39-cpu.md).

The refill companion independently switches Config between native one-word
and four-word data refill, verifies that a burst also applies DALc to every
filled word, and proves that a four-word instruction refill prefetches code
not yet executed. It keeps its generated inputs and log under
`$MAGIC_CAP_ASSETS/runtime/tx39-refill-regression/`.

The clock companion executes an identical counter loop for a fixed emulated
time at each Config RF value. It requires the counts to follow the documented
full, half, quarter, and eighth processor rates within 3%, then sets RF=`10`
with Config.Lock and proves a later full-rate write changes neither Config nor
the measured quarter rate. Its artifacts remain under
`$MAGIC_CAP_ASSETS/runtime/tx39-clock-regression/`.

The power-mode companion injects Config Halt and Doze writes. It requires the
instruction after each `MTC0` to remain pending, then uses a 62.5 ms Dino
periodic interrupt that is physically asserted but masked in Status. The pin
must clear the Config mode and resume that exact instruction without taking
an interrupt exception. Its artifacts remain under
`$MAGIC_CAP_ASSETS/runtime/tx39-power-mode-regression/`.

The branch companion injects every integer likely form and every
`BC0FL/TL` through `BC3FL/TL` form. It requires taken branches to execute
their delay slots, not-taken branches to nullify them, link forms to write
`r31` unconditionally, and `SYNC` to decode successfully. Because no external
coprocessor is connected, the harness enables the corresponding Status bits
and checks the deterministic false condition line in both directions. Its
artifacts remain under
`$MAGIC_CAP_ASSETS/runtime/tx39-branch-regression/`.

The self-debug companion covers `SDBBP` breakpoint and delay-slot entry,
Debug/DEPC moves, `DERET`, DSS, and the special suppression applied when
DERET returns to a branch and its delay slot. It also injects NMI and an
enabled ordinary interrupt at single-step boundaries. Exact-entry debugger
breakpoints require `NIS`/`OES` and snapshot the underlying EPC, Status and
Cause before the ROM debug vector can change them. Address-space taps also
inject load and store bus errors while DM is set; both must set `BsF`, leave
Cause/EPC untouched, and execute the following marker. A cached-code pass
then requires Status `NmI` to survive, followed by an explicit `MTC0`
write-one clear. Finally it checks user-mode `CACHE` privilege, all four
R3900 no-op TLB encodings, and the CpU-before-RI exception priority for an
unsupported coprocessor load. Its artifacts remain under
`$MAGIC_CAP_ASSETS/runtime/tx39-debug-regression/`.

The Dino clock companion parks the CPU and drives `masterClock` directly. It
first clears the register and requires both UARTs and Magic Bus to report
disabled, rejects UART/IrDA/Magic Bus completions, sees no SIB frame or
periodic interrupt, and requires the independent RTC to keep advancing. It
then restores the UART, Magic Bus, SIB and timer clocks and requires both UART
transmits including UART-B pulsed mode, bus completion, SIB frame boundaries
and periodic interrupt while checking uninterrupted RTC advancement. Finally,
with every master clock clear, it proves that stop-timer values 2 and 8 raise
interrupt-bank-5 bit 28 after exactly 512 and 2,048 RTC ticks. This distinguishes
the always-on power timer from the unidentified clock behind bit 14.
The same run reads the periodic timer's upper-half live counter, observes
`8 → 5`, holds 5 through ten ticks of both explicit freeze and master-clock
gating, then requires the interrupt on the fifth resumed tick.
Generated Lua, isolated configuration/NVRAM and output remain under
`$MAGIC_CAP_ASSETS/runtime/dino-clock-regression/`.

The UART DMA companion exercises the controller path that the SDK describes
but the release ROM’s PIO serial servers do not select:

```sh
python3 tools/uart_dma_regression.py
```

It parks the CPU, connects both RS-232 ports to host PTYs, and swaps UART A
and B between four-byte transmit and receive DMA. The check requires exact
host bytes and DRAM words, a final zero-based count of 3, cleared one-shot
direction enables, and both channels’ half/end interrupt bits. RX uses Dino’s
external-bus-master cache invalidation path. Artifacts remain under
`$MAGIC_CAP_ASSETS/runtime/uart-dma-regression/`.

The Dino BIU companion waits for the release ROM's memory-controller
initialization and reads configuration registers 0–4 back through the live
device. It requires the Apollo header values for 32-bit page-mode DRAM and
CS0 ROM, all CS/MCS/card wait fields, CS0 burst, refresh and watchdog. This
locks down the known board contract without inventing the undocumented DRAM
`ACK*` latency; the decode and exact cache-timing boundary are in
[`memory-map.md`](memory-map.md#bus-interface-configuration). Artifacts remain
under `$MAGIC_CAP_ASSETS/runtime/dino-biu-regression/`.

The RTC-set companion calls the development ROM's real `SetTimer` at
`0x13c04f04`. It requires the routine to return success after exercising both
`BumpTimerRough` and `BumpTimerFine`, then checks the high byte and the low
word against the requested value using the ROM's own four-tick tolerance.
Artifacts remain under `$MAGIC_CAP_ASSETS/runtime/rtc-set-regression/`.

The Magic Bus hot-plug companion starts with one AT keyboard, appends the SCTG
tail through the live machine configuration, saves and reloads while the tail
is still hidden during ROM debounce, then removes and reinserts it without
resetting MAME. It requires the ROM's command-27/address-six attach path,
addressed missing-device receive error, detach handler and both second client
attachments. Caps Lock/LED round trips after the first attachment and after
reinsertion prove that the unchanged keyboard path still carries traffic. The
expected removal signature is exactly one low-level `MagicBusError` and zero
entries into the separately announced `MagicBus_HandleMagicBusFailure`.
Artifacts remain under
`$MAGIC_CAP_ASSETS/runtime/magicbus-hotplug/`.

The PC Card harness copies the verified 840F flasher into its persistent run
directory, inserts that disposable copy after the workbench appears, and
checks common memory, CIS bytes, write/readback, Glacier card-detect signals,
and Magic Cap's live slot state. The source image and exact acquisition
instructions are in [`rom-layout.md`](rom-layout.md).

The product-level companion creates its own erased 8 MiB card; no binary is
stored in this repository:

```sh
python3 tools/storage_card_regression.py
```

Its three isolated boots prove blank-card setup and naming, persisted
`BLNK`→`RAMC`/metacluster conversion, normal remount, and live Option-insert
erase/setup with header regeneration. The first boot additionally cycles the
slot through Good, Low and Dead battery settings and requires BVD2/BVD1
codes `11`, `01` and `00`. Two following processes share the Option phase's
retained state, select the card for new items, draw and commit a Notebook
page, then reopen page 2 and require a byte-identical screenshot. All other
phases use isolated NVRAM, every phase isolates MAME configuration, and only
the intended state group plus card image are shared. Generated cards, logs,
Lua and screenshots remain under
`$MAGIC_CAP_ASSETS/runtime/storage-card-regression/`.

The longer companion drives the documented full-device backup and restore:

```sh
python3 tools/storage_backup_regression.py
```

It creates its own erased card and isolated retained state, skips the
lifecycle test's battery cycling, backs up built-in storage through Storeroom,
then restores from the card in a fresh emulator process. The gate requires
the card bytes to contain the named backup package and `FBk` marker, retained
RAM to change during restore, the real successful-restore dialog, and zero
entries into the ROM's Magic Bus recovery routine. The latter also covers
rediscovery of the attached keyboard when Magic Cap reinitializes the bus.
Artifacts remain under
`$MAGIC_CAP_ASSETS/runtime/storage-backup-regression/`.

For a preserved Simulator 1.x card, build a disposable MAME image without
modifying either classic-Macintosh input:

```sh
python3 tools/legacy_card_image.py \
  --wrapper "$MAGIC_CAP_ASSETS/research/magic-cap-1-simulator/legacy-card-current.raw" \
  --output "$MAGIC_CAP_ASSETS/runtime/legacy-1x.card"
```

The corresponding automated translation check requires an isolated NVRAM tree
in which the public
[`Translation.pkg`](https://joshcarter.com/magic_cap/packages/Translation.pkg)
has already been installed through PCLink:

```sh
python3 tools/storage_translation_regression.py \
  --wrapper "$MAGIC_CAP_ASSETS/research/magic-cap-1-simulator/legacy-card-current.raw" \
  --nvram "$TRANSLATION_NVRAM"
```

It requires the real CompatibilityCardServer to accept the card with no
generic-card failure or software reset, checks the 1.x `GMMC`/`RAMC` tuple and
metacluster, selects the card's genuine `new items` package, translates it to
Built-in storage, and opens the resulting second Notebook page. It re-hashes
all source representations afterward. `--changes` may name a separate,
headerless Simulator changes file when the fixture has one. Create the fixture
with **Don't Save Changes** clear, then power off and eject the simulated card;
a live-memory capture can contain unfinished object references and is not a
valid input.
The copyrighted Simulator/card inputs remain outside Git; the public
Simulator behavior and menu contract are documented at
[*Magic Cap Simulator*](https://www.datarover.com/Develop/MagicCap/Docs/Tools/CWMagic/Simulator.html).

The PCLink harness uses the real UART-A PTY and recovered WinPCLink framing to
install an archived package through the Storeroom computer. It fails on a
Dino receive overrun, uses a final `Ping`/`Pong` as the completed-stream
barrier, immediately closes the connection from the host with `GBye`, and
verifies that the installed object appears in post-transfer native LCD
captures. Its deterministic machine configuration keeps the modeled Magic Bus
keyboard present: an empty bus makes this ROM count unanswered address
assignment as a peripheral failure. The harness directly counts entries into
that ROM failure handler and requires zero, including during the sustained
461,876-byte browser-package transfer. Package and reference-tool download
commands, checksums, protocol notes, and alternate inputs are in
[`pclink.md`](pclink.md).

The modem probe inserts the I/O card, accepts the ROM's Hayes initialization
and dial string, sends `CONNECT`, and requires Magic Cap to emit a valid PPP
LCP frame. The live Slirp handoff, guest network settings, Web Browser 4.0
download/install command, and automated plain-HTTP browser acceptance are in
[`modem.md`](modem.md).

The build also contains `datarover840f`, `datarover840j`, and `datarover840d`
(the 1998-04-07 development ROM — see [`dev-rom.md`](dev-rom.md)). Verify all
four external ROM sets with:

```sh
cd ../mame
for set in datarover840 datarover840d datarover840f datarover840j; do
  ./datarover -rompath "$MAGIC_CAP_ASSETS/roms" -verifyroms "$set"
done
```

The serial and desk harnesses accept `--system`, so both checkpoints can be
run against any of these sets. All four pass both checkpoints. The Japan ROM
uses the same three calibration targets, then presents a localized
registration/help dialog; the desk harness dismisses its **begin** button and
checks its distinct workbench signature.

The 840F's four byte-wide flash chips receive the USA ROM's big-endian bus
lanes on first use, then persist as independent NVRAM files. This focused
regression boots a fresh set, interleaves all four saved lanes and requires
the exact ROM prefix plus erased 8 MiB tail, then boots the same unchanged
lane files in a second MAME process:

```sh
python3 tools/flash_variant_regression.py
```

Generated flash, serial logs and configuration remain under
`$MAGIC_CAP_ASSETS/runtime/flash-variant-regression/`.

`tools/devrom_tests.py` goes further with that set: it forces calls to the
development ROM's own OS unit tests and judges them with the oracle the ROM
names itself (`AnnounceNonDebugFailure`). Fourteen suites return with no
complaint. `--self-check` validates the detector; the harness also enters the
two number-format tests through the ROM's own formatter-suite wrapper so their
required locale setup is present. [`dev-rom.md`](dev-rom.md) covers the
two-phase design and the suites that need more context than a forced call
provides.

`tools/devrom_command_t.py` is the full scheduler-level acceptance run. It
queues the canonical `TestMachine_CommandTea` through the real system and user
run queues, restores the interrupted CPU context, and requires all 16 basic
suites plus `TestsComplete` to return without a ROM complaint. It also covers
the continuous buffered-sound ring through the moving-sound test. A fresh
calibrated NVRAM is the default; use `--nvram-source` to copy and reuse one.

**Machine configuration → RTC on resume.** Resuming battery-backed state
normally advances the RTC by the host wall-clock time that passed while the
machine was off. That is realistic, but it gives every headless run a
different time of day, which changes results: the original twelve-suite pass
failed six times on the host clock and passed completely with the clock
pinned. Set
**RTC on resume** to `Freeze at saved value` for reproducible runs;
`devrom_tests.py` does so by default and takes `--rtc host` to opt out. Other
harnesses start from fresh NVRAM, where no resume happens.

The 840F uses four persistent 2 MiB flash devices rather than the mask-ROM
map. Japan/840F acquisition and layout details are in
[`rom-layout.md`](rom-layout.md).

## Writing Lua automation

Points that cost time when writing a new harness:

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

## Native LCD snapshot

MAME's native snapshot mode writes one image per emulated screen. With the LCD
view active, press F12 after the startup artwork appears, or start MAME with:

```sh
mkdir -p "$MAGIC_CAP_ASSETS/captures"
cd ../mame
./datarover datarover840 \
  -rompath "$MAGIC_CAP_ASSETS/roms" \
  -window -skip_gameinfo -view LCD \
  -snapview native \
  -snapshot_directory "$MAGIC_CAP_ASSETS/captures"
```

Captures stay outside Git. `-snapview native` is also why an LCD capture can
contain valid pixels even if an interactive window was accidentally showing
the separate serial-terminal view.

## Verified boot landmarks

| Checkpoint | Evidence |
|---|---|
| Reset vector | Executes at `0xbfc00000` and jumps to the ROM's normal uncached alias |
| CPU identity | IDT monitor reports Toshiba core ID `0x2200`, 4 KiB I-cache, 1 KiB D-cache |
| RAM | Monitor reports 4,194,304 bytes |
| Serial | Exact banner and interactive `<IDT>` prompt pass; the monitor also configures UART B for 38,400 baud and exchanges one byte in each direction through RS-232 port 2 |
| Magic Cap entry | MAME debugger reaches ELF symbol `BootCap` at `0x13c1d120` |
| Early splash | The bare top hat renders before the interactive UI |
| Welcome | Circled hat, `Magic Cap™`, and `Touch the screen to begin` render and accept a pen tap |
| Calibration | Upper-left, lower-right, and center targets accept synthesized Betty ADC samples on first boot and again through Controls → Screen → touch alignment; the latter commits the new calibration and returns to Screen |
| Workbench | Live Dino buffer `0x003f6a00` reaches stable lower-workbench signature `0x9dab458b`; the clock-dependent full-screen checksum is informational |
| Persistence | 4 MiB DRAM and Dino RTC use external NVRAM files; two-process regressions prove retained-RAM power-down/on-button wake and an every-time Privacy PIN that rejects a wrong entry before unlocking |
| Power | LCD power blanks scanout without losing its framebuffer; Magic Bus Vcc-off drops and later rediscovers the accessory; AC plus charger enable raises the main-battery ADC; the real controls clamp 1–60 minutes and their AC-idle checkbox governs automatic `SLEE`/VCC-off shutdown |
| Sound output | ROM programs Betty and Dino for 11.025 kHz output; the captured startup tone measures about 750 Hz; Controls → Sound clamps the visible volume at maximum/off and makes the same effect audible/silent in the matching WAV windows |
| Sound input | One-shot SIB receive DMA captures deterministic tone/silence with all expected status; the real Stamper UI records a 1 kHz microphone source, stops and drains its SIB command, then plays an audible WAV segment |
| Built-in modem | ROM opens `System_iSoftwareModem`, keeps its 48-word telecom RX/TX ring enabled, and executes V.32 and fax code through TX39 DSP extensions; paired generic roles negotiate matching rates and complete V.32 plus LAPM; Web Browser selects an Internet Center provider mapped to `PPP dialup`, dials `555-1212`, starts its real PPP actor, completes LCP/IPCP with guest address `10.0.2.15`, exchanges dynamic TCP, sends `GET / HTTP/1.0`, receives `HTTP/1.0 200 OK`, and renders its deterministic body; its raw-IPv4 mode also traverses rootless libslirp, follows an HTTP redirect over a second TCP connection and renders the second page; direct DAA verification covers connected/off-hook and both ring edges; a held ring opens Phone Status; **receive fax** reaches live-call `AnswerModem`, both fax HDLC directions and non-silent PCM; a clocked two-DataRover product run creates a recipient, dials `5551212`, sustains image transfer, then relaunches the receiver and opens the retained In-box fax, one-page stationery and rendered page; the exchange also supplies deterministic dial tone and decodes DTMF/pulse dialing |
| Magic Bus | ROM independently assigns addresses zero and one, validates checksummed `ATKB` and `SCTG` descriptors, attaches both client classes, dispatches Set-2 Caps Lock input, and writes the LED state back; live keyboard → keyboard+SCTG tail attachment, addressed detachment, recovery and reinsertion pass with keyboard traffic after both transitions and no high-level bus failure; the IDT monitor also discovers SCTG alone, executes `FastChecksum` through function 18/command 3, and returns exact status/result through function 19/command 7; the similarly named external-modem route is correctly kept on UART B |
| PC Cards | Both Glacier-backed slots pass common-memory, CIS, write/readback and live-OS checks; blank storage setup, persistent `RAMC` remount, Option-insert reformat, Good/Low/Dead battery pins, a card-backed Notebook object and full built-in backup/restore also pass; `Translation.pkg` copies an authentic 1.x `new items` package into Built-in storage without source writes |
| PC Card Ethernet | The archived EtherLink driver initializes the 3C589, completes ARP/TCP through rootless libslirp, renders deterministic local HTTP, and carries Browser 3.5's native HTTPS Rule through a loopback Crypto Ancienne proxy; the absolute request, decrypted request, and rendered result are checked |
| PCLink | The Storeroom computer installs archived `DvorakKeyboard.pkg`; the optional 452K TLS-browser package also transfers, disconnects cleanly, and records zero ROM Magic Bus failures |
| IrDA / Beam | Two fresh peers exchange SIR discovery frames, select `bob Receiver`, and transfer either `alice Sender`'s name card or the displayed Notebook page into the receiver's Inbox |
| PC Card modem | Magic Cap detects the card, completes its Hayes sequence, emits an async-HDLC PPP LCP frame, and preserves its 16550/RX/IREQ state without a false card edge across save/load |
| Variants | Audited USA mask-ROM, USA 840F flash, Japan ROM and development ROM sets all build, verify, calibrate and reach their workbenches; fresh 840F flash also reconstructs the source ROM exactly and survives a second process |

The four systems no longer carry `MACHINE_NOT_WORKING`: the covered product
workflows and every variant are usable as intended. They retain the narrower
`MACHINE_IMPERFECT_TIMING` warning because exact Dino external-bus and
Apollo-specific nanosecond Magic Bus timing are not known; the related
General Magic patent timing is documented as a bounded reference rather than
assumed identical hardware. See
[`PLAN.md`](../PLAN.md#roadmap-closure-and-evidence-boundaries).
Magic Bus discovery, live ordered MBIC attachment/detachment/reinsertion,
multi-address topology, AT-keyboard traffic and both directions of the
monitor's SCTG request/data path are covered by headless probes. The production
`MagicBusSCSITargetClient_PeripheralRequest` is an empty stub, so no deeper
Magic Cap SCTG payload path is claimed missing.
