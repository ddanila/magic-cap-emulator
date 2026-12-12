# DataRover 840 status

Magic Cap 3.1.2j boots to the interactive workbench. The US, Japanese,
development and writable-flash variants all reach the desk. All four
carry MAME’s `MACHINE_IMPERFECT_TIMING` flag.

[Build and test](docs/mame-bringup.md) · [Documentation](docs/README.md) ·
[Recent changes](CHANGELOG.md)

## What works

| Area | Verified behavior | Evidence |
| --- | --- | --- |
| Processor and boot | IDT monitor, R3900 instructions, caches, exceptions, debug and power modes | [CPU audit](docs/tx39-cpu.md), [memory map](docs/memory-map.md) |
| Display and sound | 480×320 LCD, pen calibration, audio capture and playback | [Betty registers](docs/betty-registers.md) |
| Persistence | Suspend and wake, PIN checks, RTC, charging and idle shutoff | [Power and wake](docs/power-wake.md) |
| Cards and accessories | Storage, backup, restore, 1.x translation and live Magic Bus attachment | [Storage cards](docs/developer-archives.md#storage-cards-an-exact-os-visible-contract), [Magic Bus](docs/memory-map.md#magic-bus) |
| Transfers | Serial package installation, infrared name cards and Notebook pages | [PCLink](docs/pclink.md), [Beam](docs/irda.md) |
| Telephony | Calls between two instances, retained fax delivery and PPP over the ROM softmodem | [Built-in modem](docs/builtin-modem.md) |
| Networking | PC Card modem, Ethernet, local HTTP and proxy-assisted browsing | [PPP](docs/modem.md), [EtherLink](docs/etherlink.md), [TLS](docs/oldvcr-tls.md) |
| ROM variants | Flash persistence, localized calibration and the development ROM’s 16 basic self-test suites | [ROM layout](docs/rom-layout.md), [development ROM](docs/dev-rom.md) |
| Native apps | Shared macOS and iOS core, checkpoints, package installation and browser setup | [Apple apps](docs/apple-shell.md), [networking](docs/apple-bridges.md) |

## Roadmap closure and evidence boundaries

The [user guide coverage map](docs/user-guide.md) records the completed
product workflows. Three hardware questions remain open.

- **Dino bus timing.** The SDK establishes the BIU configuration. Exact
  cache-miss and refill timing still needs the DRAM `ACK*` latency from
  a hardware trace or Dino documentation. CS0 ROM wait states cannot
  supply that measurement.
- **Magic Bus timing.** The ROM enumerates and hot-plugs the keyboard
  and SCTG endpoints. Apollo-specific electrical timing needs measurements
  on a real device. The product ROM’s SCTG request method is a stub.
- **Clock and peripheral behavior.** Master-clock bit 14 has no confirmed
  rate or source. The ROM checks consumer IR, SPI and CHI for idle.
  Implementing transfers needs both hardware documentation and software
  that exercises them. See the [peripheral boundary](docs/memory-map.md#consumer-ir-spi-and-chi-boundary).

## Remaining verification

Check iPad orientation, simultaneous Option and pen input, and sustained
device temperature on Apple hardware. The [Apple validation notes](docs/apple-shell.md#validation)
distinguish simulator checks from physical-device observations.
