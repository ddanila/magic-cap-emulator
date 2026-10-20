// EmulatorSession.swift — UI-owned emulator session lifecycle.
//
// The session owns the core handle and is a nil-handle state machine: it
// starts on a detached task (booting), and a nil handle means the ROM could
// not boot, so the UI shows an empty state instead of a white screen.
import DataRoverKit
import DataRoverWeb
import Foundation

/// UI-owned session; the C core serializes controls and saves on its worker.
public final class EmulatorSession: ObservableObject {
    public private(set) var handle: UnsafeMutableRawPointer?
    public private(set) var alive = true
    @Published public private(set) var booting = true
    @Published public private(set) var bootError: String?
    @Published public private(set) var isPaused = false
    @Published public private(set) var saveMessage = ""
    @Published public private(set) var installing = false
    @Published public private(set) var installProgress = -1
    @Published public private(set) var packageMessage = ""
    @Published public private(set) var packageFailed = false
    @Published public private(set) var networkMessage = "Network bridge off"
    @Published public private(set) var audioMessage = ""
    @Published public private(set) var batteryMessage = ""
    @Published public var mirrorHostBattery = UserDefaults.standard.object(forKey: "datarover.battery.host") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(mirrorHostBattery, forKey: "datarover.battery.host")
            updateHostSync()
        }
    }
    @Published public private(set) var clockMessage = ""
    @Published public var syncHostClock = UserDefaults.standard.object(forKey: "datarover.clock.host") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(syncHostClock, forKey: "datarover.clock.host")
            updateHostSync()
        }
    }
    private var hostSync: HostSyncController?
    /// Platform services the host supplies (see `HostHooks`).
    public let hooks: HostHooks
    private let packagesDir: String
    private var foreground = true
    private var menuVisible = false
    private var proxy: HTTPSProxy?
    private var webProxy: WebProxy?
    @Published public var simplifyPages = UserDefaults.standard.object(forKey: "datarover.web.simplify") as? Bool ?? true {
        didSet { UserDefaults.standard.set(simplifyPages, forKey: "datarover.web.simplify") }
    }
    @Published public private(set) var webBrowserSetup: WebBrowserSetup = .idle
    private var browserInstaller = BrowserInstaller()

    @MainActor public var installedBrowserPackages: Set<String> {
        browserInstaller.completedPackageNames
    }

    public var browserInstallBusy: Bool {
        switch webBrowserSetup {
        case .downloading, .installing: true
        default: false
        }
    }

    public var installStatusTitle: String {
        if installing { return "Installing package…" }
        switch webBrowserSetup {
        case .downloading: return "Downloading browser…"
        case .installing: return "Installing browser…"
        case .needsRelaunch: return "Relaunch needed"
        case .failed: return "Installation needs attention"
        case .installed: return "Browser transferred"
        case .idle:
            if packageFailed { return "Installation needs attention" }
            return packageMessage.isEmpty ? "Packages" : "Package transferred"
        }
    }

    public enum WebBrowserSetup: Equatable {
        case idle
        case downloading
        case needsRelaunch
        case installing(String)
        case installed
        case failed(String)
    }
    private var audioOutput: HostAudioOutput?
    private let networkEnabled: Bool

    public init(nvramDir: String, cfgDir: String, packagesDir: String, romPath: String, hooks: HostHooks) {
        self.packagesDir = packagesDir
        self.hooks = hooks
        networkEnabled = UserDefaults.standard.bool(forKey: "datarover.network.enabled")
        let requestedNetwork = networkEnabled
        Task.detached(priority: .userInitiated) { [weak self] in
            // The proxy must be listening before the core opens its network,
            // because libslirp receives the port at creation.
            var startedProxy: WebProxy?
            var redirectPort: UInt16 = 0
            if requestedNetwork {
                let proxy = WebProxy(pipeline: ProxyPipeline(fetcher: UpstreamFetcher(), simplify: {
                    UserDefaults.standard.object(forKey: "datarover.web.simplify") as? Bool ?? true
                }))
                if let port = try? await proxy.start() {
                    startedProxy = proxy
                    redirectPort = port
                }
            }
            let webProxy = startedProxy
            let handle = coreCreate(nvram: nvramDir, cfg: cfgDir, rom: romPath, networkEnabled: requestedNetwork,
                                    httpRedirectPort: redirectPort)
            await MainActor.run {
                guard let self else { webProxy?.stop(); coreDestroy(handle); return }
                self.webProxy = webProxy
                self.handle = handle
                self.alive = handle != nil
                self.bootError = handle == nil ? "Could not start this ROM. Check that it is a DataRover 840 image." : nil
                self.booting = false
                if let handle {
                    coreSetPaused(handle, paused: self.isPaused)
                    self.startHostBridges(handle)
                    self.hostSync = HostSyncController(handle: handle, batteryEnabled: self.mirrorHostBattery,
                                                      clockEnabled: self.syncHostClock, active: !self.isPaused) { [weak self] battery, clock in
                        self?.batteryMessage = battery
                        self?.clockMessage = clock
                    }
                    self.updateHostSync()
                }
            }
        }
    }

    private func startHostBridges(_ handle: UnsafeMutableRawPointer) {
        audioOutput = HostAudioOutput(handle: handle)
        if !isPaused, audioOutput?.start() == false { audioMessage = "Speaker playback is unavailable" }
        guard networkEnabled else { return }
        switch coreNetworkStatus(handle) {
        case 1: networkMessage = webProxy == nil
            ? "Guest Ethernet ready; the web proxy could not start"
            : "Guest Ethernet ready; web pages load through the host"
        case -1: networkMessage = "Guest networking could not start"
        default: networkMessage = "Guest networking is starting"
        }
        let proxy = HTTPSProxy()
        proxy.start()
        self.proxy = proxy
    }

    /// A session for platforms that are never suspended mid-save.
    public convenience init(nvramDir: String, cfgDir: String, packagesDir: String, romPath: String) {
        self.init(nvramDir: nvramDir, cfgDir: cfgDir, packagesDir: packagesDir, romPath: romPath,
                  hooks: NoOpHostHooks())
    }

    public func option(_ side: Int, pressed: Bool) {
        guard let handle, !isPaused else { return }
        coreSetOption(handle, side: side, pressed: pressed)
    }

    public func setForeground(_ active: Bool) {
        foreground = active
        updatePause()
        if !active, handle != nil {
            // Leaving the foreground starts a save; the host holds an
            // assertion so the process survives until the core finishes.
            let assertion = hooks.beginSaveAssertion()
            pollSave(assertion: assertion)
        }
    }

    public func setMenuVisible(_ visible: Bool) {
        menuVisible = visible
        updatePause()
        if visible { pollSave() }
    }

    private func updatePause() {
        let paused = !foreground || (menuVisible && !installing && !browserInstallBusy)
        guard paused != isPaused else { return }
        isPaused = paused
        updateHostSync()
        if let handle { coreSetPaused(handle, paused: paused) }
        if paused { audioOutput?.stop() } else if audioOutput?.start() == false { audioMessage = "Speaker playback is unavailable" }
    }

    private func updateHostSync() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.hostSync?.update(batteryEnabled: self.mirrorHostBattery, clockEnabled: self.syncHostClock, active: !self.isPaused)
        }
    }

    public func saveNow() {
        guard let handle else { return }
        coreRequestSave(handle)
        pollSave()
    }

    private func pollSave(assertion: SaveAssertion? = nil) {
        saveMessage = "Saving…"
        let hooks = self.hooks
        Task { @MainActor [weak self] in
            defer {
                if let assertion { hooks.endSaveAssertion(assertion) }
            }
            for _ in 0..<50 {
                guard let self, let handle = self.handle else { return }
                switch coreSaveStatus(handle) {
                case .saved: self.saveMessage = "State saved"; return
                case .failed: self.saveMessage = "Could not save state. Check available storage."; return
                default: break
                }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            self?.saveMessage = "Save has not finished yet"
        }
    }

    public func restart() {
        guard let handle, !installing, !browserInstallBusy else { return }
        // Restart may restore an older guest state. Host receipts from this
        // session must not cause packages to be skipped in a different state.
        browserInstaller = BrowserInstaller()
        webBrowserSetup = .idle
        packageMessage = ""
        packageFailed = false
        audioOutput?.stop()
        coreRestart(handle)
        updateHostSync()
        if !isPaused, audioOutput?.start() == false { audioMessage = "Speaker playback is unavailable" }
    }

    /// Keep a copy of the picked package in the support directory, then
    /// install it into the running guest. The handshake is guest-paced and
    /// blocking, so it runs off the main thread; progress is polled for the
    /// UI. The caller must leave the emulator running (not paused behind a
    /// sheet), or the guest never answers the PCLink request.
    public func installPackage(_ url: URL) {
        guard handle != nil, !installing else { return }
        switch webBrowserSetup {
        case .downloading, .installing: return
        default: break
        }
        webBrowserSetup = .idle
        let packagesDir = self.packagesDir
        Task { @MainActor [weak self] in
            let data: Data
            do {
                let stored = try PackageStaging.store(url, into: URL(fileURLWithPath: packagesDir))
                data = try Data(contentsOf: stored)
            } catch {
                self?.finishInstall(ok: false, name: url.lastPathComponent)
                return
            }
            _ = await self?.install(data, name: url.lastPathComponent)
        }
    }

    /// Sends one package over the in-process PCLink. The guest must be left
    /// running on its Storeroom computer; the call waits for it.
    @discardableResult @MainActor
    private func install(_ data: Data, name: String) async -> Bool {
        guard let handle, !installing else { return false }
        installing = true
        packageFailed = false
        updatePause()
        installProgress = 0
        // The guest speaks first, and only once its Storeroom computer is
        // opened, so say what the user has to do on the device.
        packageMessage = "Installing \(name). Open the Storeroom computer on the DataRover to start the transfer."
        let poll = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, let handle = self.handle else { return }
                self.installProgress = coreInstallProgress(handle)
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
        let ok = await Task.detached(priority: .userInitiated) {
            coreInstallPackage(handle, data: data, filename: name)
        }.value
        poll.cancel()
        finishInstall(ok: ok, name: name)
        return ok
    }

    /// Downloads Web Browser 4.0 and its driver, turns networking on, then
    /// installs each package through the Storeroom computer.
    public func installWebBrowser() {
        guard handle != nil, !browserInstallBusy, !installing else { return }
        webBrowserSetup = .downloading
        packageFailed = false
        updatePause()
        packageMessage = "Downloading Web Browser…"
        let directory = URL(fileURLWithPath: packagesDir).appendingPathComponent("Web Browser")
        Task { @MainActor [weak self] in
            var files: [String: URL] = [:]
            for package in BrowserPackages.all {
                do {
                    files[package.name] = try await PackageDownloader().ensure(package, in: directory)
                } catch PackageDownloadError.checksumMismatch(let name) {
                    self?.webBrowserSetup = .failed("\(name) didn't match its expected checksum, so it wasn't installed.")
                    if let self, case .failed(let message) = self.webBrowserSetup {
                        self.packageMessage = message
                        self.updatePause()
                    }
                    return
                } catch {
                    self?.webBrowserSetup = .failed("Couldn't download \(package.name). Check the connection and try again.")
                    if let self, case .failed(let message) = self.webBrowserSetup {
                        self.packageMessage = message
                        self.updatePause()
                    }
                    return
                }
            }
            guard let self else { return }
            defer { self.updatePause() }
            guard self.networkEnabled else {
                UserDefaults.standard.set(true, forKey: "datarover.network.enabled")
                self.webBrowserSetup = .needsRelaunch
                self.packageMessage = "Guest networking is on. Quit and reopen DataRover, then choose Install Web Browser again."
                return
            }
            do {
                try await self.browserInstaller.installRemaining { package in
                    self.webBrowserSetup = .installing(package.name)
                    guard let file = files[package.name], let data = try? Data(contentsOf: file) else { return false }
                    return await self.install(data, name: package.name)
                }
                self.webBrowserSetup = .installed
                self.packageMessage = "All three packages have transferred. Accept any remaining prompts in Magic Cap, then finish the Internet Center setup below."
            } catch BrowserInstallError.transferFailed(let name) {
                let message = "The transfer of \(name) did not finish. In Magic Cap, stop and close Computer Link, then retry and reopen the Storeroom computer. Packages already transferred in this session will be skipped."
                self.webBrowserSetup = .failed(message)
                self.packageMessage = message
            } catch {
                self.webBrowserSetup = .failed("Browser installation is already running.")
                self.packageMessage = "Browser installation is already running."
            }
        }
    }

    private func finishInstall(ok: Bool, name: String) {
        installing = false
        packageFailed = !ok
        installProgress = -1
        packageMessage = ok
            ? "\(name) installed."
            : "The transfer of \(name) did not finish. Stop and close Computer Link in Magic Cap, then retry and reopen the Storeroom computer."
        updatePause()
    }

    public func clearPackageMessage() {
        packageMessage = ""
    }

    deinit {
        hostSync = nil
        proxy?.stop()
        webProxy?.stop()
        audioOutput?.stop()
        coreDestroy(handle)
    }
}
