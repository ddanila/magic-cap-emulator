# Changelog

## Unreleased

### Emulator and native apps

- Integrated [Matt Kevan’s contributions](README.md#contributors) to the
  emulator and MAME. The [macOS and iOS apps](docs/apple-shell.md) share
  the DataRover core, support checkpoints and install packages over PCLink.
- Added guest networking, audio playback, host clock and battery settings,
  and a [Web Browser 4.0 installer](docs/apple-bridges.md#web-browser-40-and-the-web-proxy)
  that can resume interrupted transfers within the same session.
- Fixed the Linux driver build and added libslirp 4.7 support to both MAME
  and the standalone network bridge. Use the latest
  [MAME custom branch](https://github.com/ddanila/mame/tree/custom)
  when rebuilding on Ubuntu 24.04.
- Fixed a startup crash with an EtherLink III card attached. Saved states
  now include the card’s packet buffers and byte counts. Older checkpoints
  with the card attached may require a fresh boot from NVRAM.

### Verification

- Added [local and CI checks](docs/mame-bringup.md#automated-checks)
  for build dependencies, the Apple C interface, the host clock and all
  four DataRover machine definitions. The Linux build runs on demand.
- Updated the battery regression for the mirrored charge floor. The
  framebuffer comparison now reports a missing SDL3 shim before booting.
