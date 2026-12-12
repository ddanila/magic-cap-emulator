# Apple development archive

These 12 plans and 9 design notes describe Matt Kevan’s work from September
2026. They record decisions at different points in development. Some commands
refer to his fork or to files that have since moved. For current instructions,
use the [build guide](../mame-bringup.md), [Apple app guide](../apple-shell.md)
and [networking guide](../apple-bridges.md). See [PLAN.md](../../PLAN.md)
for current coverage and limitations.

## How the design changed

| Topic | Historical documents | Current implementation |
| --- | --- | --- |
| First Mac app | [Wrapper design](specs/2026-09-16-mac-app-design.md), [wrapper plan](plans/2026-09-16-mac-app.md), [SDL design](specs/2026-09-16-native-shell-design.md), [SDL plan](plans/2026-09-16-native-shell.md) | The SwiftUI app replaced the launcher bundle. SDL remains useful for command-line testing. |
| Package installation | [Connectivity design](specs/2026-09-17-connectivity-design.md), [PCLink plan](plans/2026-09-17-pclink-install.md) | Both Apple apps use in-process PCLink. The [serial harness](../pclink.md) still uses a terminal device. |
| Shared emulator | [Core design](specs/2026-09-17-shared-core-design.md), [extraction plan](plans/2026-09-17-shared-core.md) | The C++ core lives in MAME. The [Swift package](../../apple/DataRoverKit) declares the subset of its C interface used by the apps. |
| iOS | [Design](specs/2026-09-17-ios-shell-design.md), [first app](plans/2026-09-17-ios-shell.md), [landscape controls and saves](plans/2026-09-19-ios-shell.md) | The two similarly named plans cover successive stages. The project moved from `ios/DataRover` to [apple/DataRover](../../apple/DataRover). |
| Shared Apple project | [Design](specs/2026-09-21-cross-platform-app-design.md), [package extraction](plans/2026-09-21-cross-platform-stage1-extract.md), [Mac target](plans/2026-09-21-cross-platform-stage2-macos.md) | One Xcode project contains the DataRover and DataRoverMac schemes. |
| Networking and audio | [Initial investigation](plans/2026-09-19-host-sync-network-packages-tls.md), [bridge design](specs/2026-09-25-apple-network-https-audio-design.md), [implementation](plans/2026-09-25-apple-network-https-audio.md) | See [Apple bridges](../apple-bridges.md) for network dependencies, guest settings and sound output. |
| Clock and battery | [Design](specs/2026-09-27-host-clock-battery.md), [plan](plans/2026-09-27-host-clock-battery.md) | The [current battery mapping](../apple-shell.md#host-clock-and-battery) keeps mirrored charge above the guest’s communications cutoff. |
| Browser | [Proxy design](specs/2026-09-28-web-upgrade-proxy-design.md), [installer plan](plans/2026-09-28-web-upgrade-proxy.md) | The [browser guide](../apple-bridges.md#web-browser-40-and-the-web-proxy) covers installation, interrupted transfers and browsing. |
