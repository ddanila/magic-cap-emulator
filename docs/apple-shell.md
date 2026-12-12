# DataRover on macOS and iOS

The apps share [DataRoverKit](../apple/DataRoverKit) and the MAME core.
The [Xcode project](../apple/DataRover/project.yml) targets arm64 and sets
both deployment targets to 26.0.

## Build and import a ROM

Use an Apple silicon Mac with Xcode. Follow the [MAME build](mame-bringup.md#clone-and-build)
to generate headers in the sibling `../mame` checkout, then build the
[network dependencies](apple-bridges.md#building-the-apple-targets).

### macOS app

From the repository root, run

```sh
tools/build_mac_swift_app.sh && open build/DataRover.app
```

The script stages the signed Xcode product with its sandbox entitlements.
Set `CONFIG=Release` for a release build. In Xcode, use the
`DataRoverMac` scheme in `apple/DataRover/DataRover.xcodeproj`.

### iOS app

Open the same project and run the `DataRover` scheme on an arm64 device
or simulator. On a device, put the ROM in Files first.

In either app, choose **Import ROM** and select
`roms/datarover840/magiccap-usa.image` from the asset tree. The verified US
image has SHA-256 `94785cb334f14eac00ed200af014c35972b4f25694103bc6a49b3afa280a6f1b`.
Follow the [first-boot calibration](mame-bringup.md#run-magic-cap).

## Controls and installation

Tap the General Magic logo for **Save state**, **Restart**, **Load package**
and **Install Web Browser**. On iOS, hold either Option control while
touching the display. They share one guest input with independent releases.
On macOS, click or drag to use the pen. The left and right Option keys
send key codes 58 and 61. The File menu includes **Install Package** (⇧⌘I)
and **Save State** (⌘S). Pause or resume from View.

Both apps stage a selected package in `packages/` and use in-process
PCLink. Open the computer in Magic Cap’s Storeroom to start the transfer.
The guest sends the first message. The core configures the Magic Bus
accessory on first boot. See [browser setup and retries](apple-bridges.md#web-browser-40-and-the-web-proxy).

## Saves and recovery

The iOS support root is the app’s Documents directory. On macOS, open
**Settings → Support folder** to reveal the sandbox in Finder.

```text
~/Library/Containers/com.example.DataRover.mac/Data/Library/Application Support/DataRover
```

Both roots contain `roms/`, `nvram/`, `cfg/` and `packages/`. The sandbox
does not migrate the old launcher’s `~/Library/Application Support/DataRover`.
Import the original ROM again if upgrading from that launcher.

A complete MAME checkpoint is atomically replaced on background/menu entry,
manual save, clean shutdown and every 60 seconds while running. iOS background
saving uses a bounded background task. Relaunch restores the checkpoint;
invalid saves fall back to booting from NVRAM. If a restored screen does not
repaint within three seconds of a tap, the core preserves its checkpoint and
battery-backed RAM beside their original files with a `.stuck-<timestamp>`
suffix, then cold boots. Force termination before a save finishes can lose
changes since the previous checkpoint. Saves are tied to the current core's
state format; NVRAM fallback may contain older data.

### Guest power-off and tap to wake

Tap once to wake a sleeping DataRover. The core converts that stroke
into a 200 ms power button press. Wait for **Cleaning up…** to finish
before tapping again. Waking disarms the first-touch recovery check.

A powered-down guest can look like a frozen checkpoint. Five examined
snapshots showed `POWER_CONTROL=0x60002408` with VCC off
(`0x10c001c4`, bit 0) and the R3900 halted at `0x13c3b1c8`.
This state is distinct from the scheduler issue described below.

## Host clock and battery

Dino counts 32,768 Hz ticks in a 40-bit RTC. NVRAM can account for elapsed
host time on boot, while restoring a checkpoint restores the saved counter.
The app sets the calendar through Magic Cap’s own code. Both settings
below default to on under **Bridges**.

- **Sync date and time with host** sends the host's local wall time on launch,
  on resume and when the host clock or time zone jumps. The core does not touch
  the RTC or any timer. It maps a small host-owned callback at `0x01000000` and
  appends it to Magic Cap's own user run queue (`0x108b4`) while the CPU is in
  the idle loop. The callback calls the ROM's calendar setter (`0x13d37804`,
  identified from the SDK), which updates the saved calendar offset and posts
  the guest's clock-change notification. Eleven ROM words are checked first;
  any other ROM reports "unavailable" rather than writing guessed addresses.
  Save, pause, restart and shutdown wait for a queued callback to finish, for
  at most five seconds. If the guest stops draining its run queue (for example,
  it powered itself off), the core disables the callback, lets those
  operations proceed, and retries at the next idle point. A checkpoint may
  therefore hold a disabled entry. The callback is reinstalled after restore,
  before the guest runs, so that entry is harmless.
- **Mirror host battery** reads the host's main battery every 15 seconds while
  running and on resume. The driver's `HOST_BATTERY` input maps 0–100% onto the
  ROM's calibration range and overrides the AC-adapter state. The synthetic
  charger stays idle while mirroring, and the backup cell always reads healthy.
  A host with no battery (a desktop Mac, the simulator) releases the override
  instead of reporting 0%. The level never goes below 330 counts (about 35%),
  just above the ROM's 320-count warning point: below it Magic Cap turns off
  communications, which would cut guest networking and PCLink transfers
  whenever the host runs low.

## Shared package layout

| Target | Responsibility |
| --- | --- |
| `CDataRoverABI` | Declares the C functions Swift uses. `tools/check_core_abi.py` compares them with the MAME header. |
| `DataRoverKit` | Screen geometry, ROM checks, package staging, paths and save status |
| `DataRoverWeb` | Package downloads, page conversion and web proxy |
| `DataRoverShell` | SwiftUI controls, core lifecycle, pen routing and Metal display |

The Metal view checks for changed frames at 30 Hz and stops while paused.
The core compiler wrappers use ccache when available. Run `ccache -s` to
inspect it. After changing `project.yml` or the core file list, regenerate
the project from `apple/DataRover` with
`xcodegen generate && python3 scripts/inject_mame_sources.py`.
The [development archive](superpowers/README.md) records earlier source layouts.

## Validation

Run `swift test --package-path apple/DataRoverKit` for the shared package.
For touch acceptance, use a dedicated iPhone 17 Pro simulator with the
ROM at `Documents/roms/datarover840/magiccap-usa.image`. Start with a
fresh guest or move `Documents/cfg/session.sta` aside with the app stopped.

```sh
xcodebuild test -project apple/DataRover/DataRover.xcodeproj -scheme DataRover \
  -destination "platform=iOS Simulator,name=iPhone 17 Pro"
```

Without a ROM the test skips. Calibration also skips unless the landscape
window is 874×402 points. A successful full run requires the welcome tap
and three calibration taps to repaint the display.

The macOS build, launch, signing and checkpoint checks passed during
development. That session could not verify on-screen rendering, pointer
alignment, Option input or menus from screen captures. The iPad simulator
showed a clipped portrait view. Confirm orientation, Option chords and
sustained device temperature on hardware.

### Checkpoint freeze and restart

Saving and restoring from the headless OSD's screen update callback was unsafe:
that callback executes inside `screen_device::vblank_begin`, before its timer
has been rearmed. Loading a checkpoint there replaced scheduler time while
an older timer callback was still on the stack. On the frozen macOS app,
scheduler base time was 13,890 seconds but the active screen timer was at
438 seconds. The scheduler replayed screen ticks without returning to CPU
execution or completing an already-pending exit. The native input queue and
Restart flag were set correctly; the displayed frame remained unchanged.

The core now services controls, snapshots and framebuffer publication from
`MACHINE_NOTIFY_TIMESLICE`, after the scheduler has returned. Frame copies and
queued input retain a 60 Hz cadence; restart, save, pause and shutdown are
checked at every safe boundary. Restart recreates the machine instead of
soft-resetting its sound streams. Existing `.restart-<timestamp>` and
`.stuck-<timestamp>` backups are retained by the recovery paths.

Run the macOS regression against the actual built core:

```sh
CORE_LIBRARY=/absolute/path/to/libDataRoverCoreMac.a \
ROM_PATH=/absolute/path/to/magiccap-usa.image \
  tools/test_core_checkpoint.sh
```

This isolated test checks that the first tap repaints before recovery can
mask a freeze and that restart finishes within three seconds. The runner
has a 90-second limit. The same library and ROM variables work with
`tools/test_core_host_battery.sh` and `tools/test_core_power_wake.sh`.
