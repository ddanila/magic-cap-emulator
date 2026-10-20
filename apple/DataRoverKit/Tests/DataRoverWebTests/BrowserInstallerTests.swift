import Testing
@testable import DataRoverWeb

@MainActor
struct BrowserInstallerTests {
    @Test func `retry resumes at the failed package`() async throws {
        let installer = BrowserInstaller()
        var attempts: [String] = []
        await #expect(throws: BrowserInstallError.transferFailed("WebBrowser40.mc2")) {
            try await installer.installRemaining { package in
                attempts.append(package.name)
                return package.name != "WebBrowser40.mc2"
            }
        }
        #expect(attempts == ["EtherLinkIII.pkg", "WebBrowser40.mc2"])
        attempts = []
        try await installer.installRemaining { package in
            attempts.append(package.name)
            return true
        }
        #expect(attempts == ["WebBrowser40.mc2", "MagicJavaScript.pkg"])
        attempts = []
        try await installer.installRemaining { package in
            attempts.append(package.name)
            return true
        }
        #expect(attempts.isEmpty)
    }

    @Test func `a failed first package remains eligible for retry`() async throws {
        let installer = BrowserInstaller()
        await #expect(throws: BrowserInstallError.transferFailed("EtherLinkIII.pkg")) {
            try await installer.installRemaining { _ in false }
        }
        var attempts: [String] = []
        try await installer.installRemaining { package in
            attempts.append(package.name)
            return true
        }
        #expect(attempts == BrowserPackages.all.map(\.name))
    }

    @Test func `a new guest session does not inherit completed transfers`() async throws {
        let first = BrowserInstaller()
        try await first.installRemaining { _ in true }
        let second = BrowserInstaller()
        var attempts: [String] = []
        try await second.installRemaining { package in
            attempts.append(package.name)
            return true
        }
        #expect(attempts == BrowserPackages.all.map(\.name))
    }

    @Test func `a second request cannot start another transfer while one is running`() async throws {
        let installer = BrowserInstaller()
        try await installer.installRemaining { _ in
            await #expect(throws: BrowserInstallError.alreadyRunning) {
                try await installer.installRemaining { _ in
                    Issue.record("A concurrent request reached the transfer callback")
                    return true
                }
            }
            return true
        }
    }
}
