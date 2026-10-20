public enum BrowserInstallError: Error, Equatable {
    case transferFailed(String)
    case alreadyRunning
}

/// One browser setup attempt and its retries within a running guest session.
@MainActor
public final class BrowserInstaller {
    public private(set) var completedPackageNames: Set<String> = []
    private var running = false
    public nonisolated init() {}

    public func installRemaining(_ install: (BrowserPackage) async -> Bool) async throws {
        guard !running else { throw BrowserInstallError.alreadyRunning }
        running = true
        defer { running = false }
        for package in BrowserPackages.all where !completedPackageNames.contains(package.name) {
            guard await install(package) else {
                throw BrowserInstallError.transferFailed(package.name)
            }
            completedPackageNames.insert(package.name)
        }
    }
}
